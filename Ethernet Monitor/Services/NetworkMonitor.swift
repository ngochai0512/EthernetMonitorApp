//
//  NetworkMonitor.swift
//  Ethernet Monitor
//
//  Observable facade over the network services; publishes link state.
//
//  Created by Ngọc Hải on 17/8/26.
//

import Foundation
import Observation
import Network

// MARK: - Facade

@Observable
@MainActor
final class NetworkMonitor {
	// MARK: Dependencies

	private let pathMonitor: PathMonitoring
	private let queue = DispatchQueue(label: "NetworkMonitor")
	private let addressProvider: InterfaceAddressProviding
	private let mediaProvider: MediaInfoProviding
	private let gatewayProvider: GatewayProviding
	private let settings: AppSettingsProviding
	private let notifier: NotificationDispatching
	private let throughput: ThroughputMonitor

	// MARK: - Published state (public API)

	var isConnected: Status = .disconnected
	var connectionType: ConnectionType = .other
	var interfaceName = "-"
	var ipv4Address: String = "-"
	var ipv6Address: String = "-"
	var gateway: String = "-"
	var negotiatedSpeed: NegotiatingSpeed = .unknown
	var duplexMode: DuplexMode = .unknown

	// Throughput — mirrored from ThroughputMonitor for Observation
	var downloadRate: Double = 0   // bytes/sec
	var uploadRate: Double = 0
	var rateHistory: [RateSample] = []

	// MARK: - Internal bookkeeping

	@ObservationIgnored private var isRecordingRates = false
	@ObservationIgnored private var graphInterval = 0.5

	@ObservationIgnored private var previousStatus: Status = .disconnected
	@ObservationIgnored private var previousDuplex: DuplexMode = .unknown
	@ObservationIgnored private var previousSpeed: NegotiatingSpeed = .unknown
	@ObservationIgnored private var lastMediaRefresh: Date = .distantPast
	@ObservationIgnored private var lastGatewayRefresh: Date = .distantPast

	@ObservationIgnored private var shouldNotifyConnection: Bool {
		settings.enableNotifications && settings.notifyConnection
	}
	@ObservationIgnored private var shouldNotifyHalfDuplex: Bool {
		settings.enableNotifications && settings.notifyHalfDuplex
	}
	@ObservationIgnored private var shouldNotifySpeedFallback: Bool {
		settings.enableNotifications && settings.notifySpeedFallback
	}

	// Compat mirrors; the timer lives in ThroughputMonitor.
	@ObservationIgnored fileprivate var byteCounterTimer: Timer? { nil }
	@ObservationIgnored fileprivate var lastByteCounts: InterfaceByteCounts? {
		get { nil }
		set { }
	}

	// MARK: - Init (nil = system default)

	init(
		pathMonitor: PathMonitoring? = nil,
		addressProvider: InterfaceAddressProviding? = nil,
		mediaProvider: MediaInfoProviding? = nil,
		gatewayProvider: GatewayProviding? = nil,
		settings: AppSettingsProviding? = nil,
		notifier: NotificationDispatching? = nil,
		throughput: ThroughputMonitor? = nil
	) {
		// Defaults resolve here: parameter defaults evaluate nonisolated.
		self.pathMonitor = pathMonitor ?? SystemPathMonitor()
		self.addressProvider = addressProvider ?? SystemInterfaceAddressProvider()
		self.mediaProvider = mediaProvider ?? SystemMediaInfoProvider()
		self.gatewayProvider = gatewayProvider ?? SystemGatewayProvider()
		self.settings = settings ?? AppSettings()
		self.notifier = notifier ?? NotificationDispatcher.shared

		let interval = self.settings.graphInterval
		self.graphInterval = interval
		let monitor = throughput ?? ThroughputMonitor(interval: interval)
		self.throughput = monitor

		// Mirror throughput rates into published state.
		monitor.onUpdate = { [weak self] in
			guard let self else { return }
			Task { @MainActor in
				self.downloadRate = monitor.downloadRate
				self.uploadRate = monitor.uploadRate
				self.rateHistory = monitor.rateHistory
			}
		}

		self.pathMonitor.start(queue: queue) { [weak self] path in
			guard let self else { return }
			Task { @MainActor in
				self.update(from: path)
			}
		}

		monitor.setInterface(interfaceName)
		monitor.start(interval: interval, resetHistory: true)
		// Publish the initial (zero) rates immediately.
		self.downloadRate = monitor.downloadRate
		self.uploadRate = monitor.uploadRate
		self.rateHistory = monitor.rateHistory
		isRecordingRates = true
	}

	/// Zero-arg init for the app and previews.
	convenience init(interval: TimeInterval? = nil) {
		let s = AppSettings()
		let iv = interval ?? s.graphInterval
		self.init(
			pathMonitor: SystemPathMonitor(),
			addressProvider: SystemInterfaceAddressProvider(),
			mediaProvider: SystemMediaInfoProvider(runner: SystemProcessRunner()),
			gatewayProvider: SystemGatewayProvider(runner: SystemProcessRunner()),
			settings: s,
			notifier: NotificationDispatcher.shared,
			throughput: ThroughputMonitor(interval: iv)
		)
	}

	// No deinit: teardown belongs to the collaborators (deinit is nonisolated).

	// MARK: - Path updates

	private func update(from path: NWPath) {
		let oldInterface = interfaceName
		let oldStatus = isConnected
		let newStatus = PathMonitorHelpers.status(for: path)
		let newConnectionType = PathMonitorHelpers.connectionType(for: path)
		let newInterfaceName = PathMonitorHelpers.interfaceName(for: path)

		if newStatus != previousStatus {
			if newStatus == .connected {
				if shouldNotifyConnection {
					notifier.notify(
						title: "Connected",
						body: "Now connected via \(newConnectionType.displayName) (\(newInterfaceName)).")
				}
			} else {
				if shouldNotifyConnection {
					notifier.notify(
						title: "Disconnected",
						body: "\(oldInterface) went offline.")
				}
			}
			previousStatus = newStatus
		}

		if newStatus == .disconnected {
			throughput.resetRates()
			syncThroughput()
		}

		if oldInterface != newInterfaceName {
			throughput.setInterface(newInterfaceName)
			throughput.resetRates()
			syncThroughput()
		}

		isConnected = newStatus
		connectionType = newConnectionType
		interfaceName = newInterfaceName
		throughput.setInterface(newInterfaceName)

		if oldInterface != newInterfaceName || oldStatus != newStatus {
			refreshAddresses()
			Task {
				await refreshMediaInfo()
				await refreshGateway()
			}
		}
	}

	private func syncThroughput() {
		downloadRate = throughput.downloadRate
		uploadRate = throughput.uploadRate
		rateHistory = throughput.rateHistory
	}

	// MARK: - Address / media / gateway

	func refreshAddresses() {
		guard interfaceName != "-" else {
			ipv4Address = "-"
			ipv6Address = "-"
			return
		}
		let ips = addressProvider.ipAddress(for: interfaceName)
		ipv4Address = ips.ipv4 ?? "-"
		ipv6Address = ips.ipv6 ?? "-"
	}

	func refreshMediaInfo() async {
		guard Date().timeIntervalSince(lastMediaRefresh) > 5 else { return }
		lastMediaRefresh = Date()

		guard interfaceName != "-" else {
			duplexMode = .unknown
			negotiatedSpeed = .unknown
			return
		}
		let result = await mediaProvider.fetch(interface: interfaceName)
		duplexMode = result.duplex
		negotiatedSpeed = result.speed

		if shouldNotifyHalfDuplex, duplexMode == .half, previousDuplex != .half {
			notifier.notify(
				title: "Half-duplex detected",
				body: "The Ethernet link fell back to half-duplex. Double-check your converter or Ethernet cable.")
		}
		previousDuplex = duplexMode

		if shouldNotifySpeedFallback, negotiatedSpeed != .unknown, previousSpeed != .unknown,
		   negotiatedSpeed.bitsPerSecond < previousSpeed.bitsPerSecond {
			notifier.notify(
				title: "Link speed downgraded",
				body: "\(interfaceName): \(previousSpeed.displayNegotiatingSpeed) → \(negotiatedSpeed.displayNegotiatingSpeed)")
		}
		previousSpeed = negotiatedSpeed
	}

	func refreshGateway() async {
		guard Date().timeIntervalSince(lastGatewayRefresh) > 5 else { return }
		lastGatewayRefresh = Date()

		guard isConnected == .connected else {
			gateway = "-"
			return
		}
		gateway = await gatewayProvider.fetch()
		if gateway.isEmpty {
			gateway = "-"
		}
	}

	// MARK: - Rate recording

	func startRateRecording() {
		isRecordingRates = true
		if rateHistory.isEmpty {
			rateHistory.append(RateSample(date: .now, download: downloadRate, upload: uploadRate))
			// Keep the throughput store in sync.
			throughput.rateHistory = rateHistory
		}
	}

	func stopRateRecording() {
		isRecordingRates = false
		// Keep the last frame so reopening doesn't flash empty.
	}

	// MARK: - Throughput facade

	func startByteCounter(interval: TimeInterval? = nil, resetHistory: Bool = false) {
		let next = interval ?? graphInterval
		// Restart dedup lives in ThroughputMonitor; just track the interval.
		graphInterval = next
		if resetHistory {
			rateHistory.removeAll()
		}
		throughput.start(interval: next, resetHistory: resetHistory)
		syncThroughput()
	}

	func setGraphInterval(_ interval: TimeInterval) {
		startByteCounter(interval: interval)
	}

	func stopByteCounter(keepRates: Bool = false) {
		throughput.stop(keepRates: keepRates)
		if !keepRates {
			rateHistory.removeAll()
		}
		syncThroughput()
	}

	// MARK: - Compat shims (used by tests)

	nonisolated static func getDuplexModeAndNegotiatingSpeed(interface: String) -> String {
		// Legacy helper; new code injects MediaInfoProvider instead.
		let runner = SystemProcessRunner()
		var out = ""
		let sem = DispatchSemaphore(value: 0)
		Task {
			out = await runner.run("/usr/sbin/networksetup", args: ["-getmedia", interface])
			sem.signal()
		}
		sem.wait()
		return out
	}

	nonisolated static func parseEthernetMedia(_ output: String) -> (speed: String?, duplex: String?) {
		SystemMediaInfoProvider().parse(output)
	}

	nonisolated private static func runProcess(_ executablePath: String, args: [String]) -> String {
		let runner = SystemProcessRunner()
		var out = ""
		let sem = DispatchSemaphore(value: 0)
		Task {
			out = await runner.run(executablePath, args: args)
			sem.signal()
		}
		sem.wait()
		return out
	}

	nonisolated private static func ipAddress(for iface: String) -> (ipv4: String?, ipv6: String?) {
		SystemInterfaceAddressProvider.ipAddress(for: iface)
	}

	nonisolated private static func numericAddress(_ sa: UnsafeMutablePointer<sockaddr>) -> String {
		var host = [CChar](repeating: 0, count: Int(NI_MAXHOST))
		guard getnameinfo(sa, socklen_t(sa.pointee.sa_len),
						  &host, socklen_t(host.count),
						  nil, 0, NI_NUMERICHOST) == 0 else {
			return ""
		}
		return String(cString: host)
	}
}

// MARK: - Enum mapping shims

extension NetworkMonitor {
	func duplexEnum(from raw: String?) -> DuplexMode {
		SystemMediaInfoProvider().duplexEnum(from: raw)
	}

	func speedEnum(from raw: String?) -> NegotiatingSpeed {
		SystemMediaInfoProvider().speedEnum(from: raw)
	}
}

extension NetworkMonitor {
	func snapshot() -> NetworkInfo {
		NetworkInfo(
			connectionType: connectionType,
			isConnected: isConnected,
			ipv4Address: ipv4Address,
			ipv6Address: ipv6Address,
			gateway: gateway,
			uploadBytes: uploadRate,
			downloadBytes: downloadRate,
			duplexMode: duplexMode,
			negotiatedSpeed: negotiatedSpeed
		)
	}
}
