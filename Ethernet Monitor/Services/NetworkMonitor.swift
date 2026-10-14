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

	// Derived: half-duplex is the only degraded-link signal we track.
	var isLinkDegraded: Bool {
		duplexMode == .half
	}

	// Throughput — mirrored from ThroughputMonitor for Observation
	var downloadRate: Double = 0   // bytes/sec
	var uploadRate: Double = 0
	var rateHistory: [RateSample] = []

	// MARK: - Internal bookkeeping

	@ObservationIgnored private var graphInterval = 0.5
	// Default true so metrics show until a view reports otherwise.
	@ObservationIgnored private var menuBarNeedsRates = true
	@ObservationIgnored private var popoverVisible = false

	// Nil until the first path reading, so launch doesn't announce the initial state.
	@ObservationIgnored private var previousStatus: Status?
	@ObservationIgnored private var previousDuplex: DuplexMode = .unknown
	@ObservationIgnored private var previousSpeed: NegotiatingSpeed = .unknown
	@ObservationIgnored private var lastMediaRefresh: Date = .distantPast
	@ObservationIgnored private var lastGatewayRefresh: Date = .distantPast

	@ObservationIgnored private var shouldNotifyConnection: Bool {
		settings.shouldNotifyConnection
	}
	@ObservationIgnored private var shouldNotifyHalfDuplex: Bool {
		settings.shouldNotifyHalfDuplex
	}
	@ObservationIgnored private var shouldNotifySpeedFallback: Bool {
		settings.shouldNotifySpeedFallback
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
		// [weak self] avoids a monitor → onUpdate → monitor retain cycle.
		// onUpdate fires on the main run loop, so no actor hop is needed.
		monitor.onUpdate = { [weak self] in
			guard let self else { return }
			MainActor.assumeIsolated {
				self.syncThroughput()
			}
		}

		self.pathMonitor.start(queue: queue) { [weak self] path in
			guard let self else { return }
			Task { @MainActor in
				self.update(from: path)
			}
		}

		monitor.setInterface(interfaceName)
		// Publish the initial (zero) rates immediately.
		self.downloadRate = monitor.downloadRate
		self.uploadRate = monitor.uploadRate
		self.rateHistory = monitor.rateHistory
		// Sampling starts only once it is both wanted and connected.
		applySamplingPolicy()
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
		let status = PathMonitorHelpers.status(for: path)
		let connectionType = PathMonitorHelpers.connectionType(for: path)
		let interfaceName = PathMonitorHelpers.interfaceName(for: path)
		Task {
			await apply(status: status, connectionType: connectionType, interfaceName: interfaceName)
		}
	}

	/// Applies one path reading. A status or interface change refreshes link
	/// details immediately, bypassing the throttles, so old values can't linger.
	func apply(status newStatus: Status, connectionType newConnectionType: ConnectionType, interfaceName newInterfaceName: String) async {
		let oldInterface = interfaceName
		let oldStatus = isConnected

		if let previous = previousStatus, newStatus != previous {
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
		}
		previousStatus = newStatus

		if newStatus == .disconnected {
			throughput.resetRates()
			syncThroughput()
		}

		if oldInterface != newInterfaceName {
			throughput.setInterface(newInterfaceName)
			throughput.resetRates()
			syncThroughput()
			// Forget the old link's baseline so the next reading can't
			// trigger a false "speed downgraded" across interfaces.
			previousSpeed = .unknown
			previousDuplex = .unknown
		}

		isConnected = newStatus
		connectionType = newConnectionType
		interfaceName = newInterfaceName
		// Sampling follows connectivity: off while offline, on when visible.
		applySamplingPolicy()

		if oldInterface != newInterfaceName || oldStatus != newStatus {
			lastMediaRefresh = .distantPast
			lastGatewayRefresh = .distantPast
			await refreshAddresses()
			await refreshMediaInfo()
			await refreshGateway()
		}
	}

	private func syncThroughput() {
		downloadRate = throughput.downloadRate
		uploadRate = throughput.uploadRate
		rateHistory = throughput.rateHistory
	}

	// MARK: - Address / media / gateway

	func refreshAddresses() async {
		guard interfaceName != "-" else {
			ipv4Address = "-"
			ipv6Address = "-"
			return
		}
		let name = interfaceName
		let ips = await addressProvider.ipAddress(for: name)
		// Drop the result if the interface changed while the lookup ran.
		guard name == interfaceName else {
			return
		}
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

	// MARK: - Sampling policy

	/// Rates are sampled only when visible and connected; the rest of the time
	/// the timer (and its syscalls) stays off.
	nonisolated static func shouldSampleRates(wantsRates: Bool, isConnected: Bool) -> Bool {
		wantsRates && isConnected
	}

	/// True while the throughput timer is scheduled.
	var isSampling: Bool {
		throughput.isRunning
	}

	/// The menu-bar label shows live rates (metrics mode).
	func setMenuBarNeedsRates(_ needsRates: Bool) {
		menuBarNeedsRates = needsRates
		applySamplingPolicy()
	}

	/// The popover (and its graph) is open.
	func setPopoverVisible(_ visible: Bool) {
		popoverVisible = visible
		applySamplingPolicy()
	}

	private var wantsRates: Bool {
		menuBarNeedsRates || popoverVisible
	}

	private func applySamplingPolicy() {
		let shouldSample = Self.shouldSampleRates(
			wantsRates: wantsRates,
			isConnected: isConnected == .connected
		)
		if shouldSample {
			throughput.start(interval: graphInterval, resetHistory: false)
		} else {
			throughput.stop(keepRates: true)
		}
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
		graphInterval = interval
		applySamplingPolicy()
	}

	func stopByteCounter(keepRates: Bool = false) {
		throughput.stop(keepRates: keepRates)
		if !keepRates {
			rateHistory.removeAll()
		}
		syncThroughput()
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
