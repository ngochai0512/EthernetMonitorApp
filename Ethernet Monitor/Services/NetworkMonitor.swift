//
//  NetworkMonitor.swift
//  Ethernet Monitor
//
//  Observable link state plus orchestration over the traffic, usage, and
//  hand-off state owners.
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
	private let transportProvider: EthernetTransportProviding
	private let settings: AppSettingsProviding
	private let notifier: NotificationDispatching
	private var settingsBridge: SettingsPolicyBridge?

	// Owned state; views can migrate to these directly.
	let traffic: TrafficState
	let usage: UsageState
	let handoff: HandoffState
	let log: NetworkLogState
	let ping: PingState

	// MARK: - Published state (public API)

	var isConnected: Status = .disconnected
	var connectionType: ConnectionType = .other
	var interfaceName = "-"
	var ipv4Address: String = "-"
	var ipv6Address: String = "-"
	var gateway: String = "-"
	var negotiatedSpeed: NegotiatingSpeed = .unknown
	var duplexMode: DuplexMode = .unknown
	/// The port the NIC is presented on, from networksetup (e.g. "USB 10/100/1000 LAN").
	var hardwarePort: String = "-"
	/// How the link is attached; `.unknown` until the registry has been read.
	var ethernetTransport: EthernetTransport = .unknown

	// Derived: half-duplex is the only degraded-link signal we track.
	var isLinkDegraded: Bool {
		duplexMode == .half
	}

	// Throughput — owned by TrafficState, forwarded for the existing view API.
	var downloadRate: Double { traffic.downloadRate }
	var uploadRate: Double { traffic.uploadRate }
	var rateHistory: [RateSample] { traffic.rateHistory }

	// Usage recap — owned by UsageState, forwarded for the existing view API.
	var usageHistory: UsageHistory { usage.history }

	// MARK: - Internal bookkeeping

	// Nil until the first path reading, so launch doesn't announce the initial state.
	@ObservationIgnored private var previousStatus: Status?
	@ObservationIgnored private var previousDuplex: DuplexMode = .unknown
	@ObservationIgnored private var previousSpeed: NegotiatingSpeed = .unknown
	@ObservationIgnored private var lastMediaRefresh: Date = .distantPast
	@ObservationIgnored private var lastGatewayRefresh: Date = .distantPast
	/// Transport is cached per interface: it can't change without one.
	@ObservationIgnored private var lastTransportInterface: String?
	/// Newest path reading waiting for the in-flight apply to finish.
	@ObservationIgnored private var pendingPath: PathReading?
	@ObservationIgnored private var isApplyingPath = false
	/// True once the hand-off has reported a failure, so repeats stay quiet.
	@ObservationIgnored private var previousHandoffFailed = false

	private struct PathReading {
		let status: Status
		let connectionType: ConnectionType
		let interfaceName: String
	}

	private var shouldNotifyConnection: Bool {
		settings.shouldNotifyConnection
	}
	private var shouldNotifyHalfDuplex: Bool {
		settings.shouldNotifyHalfDuplex
	}
	private var shouldNotifySpeedFallback: Bool {
		settings.shouldNotifySpeedFallback
	}

	// MARK: - Init (nil = system default)

	init(
		pathMonitor: PathMonitoring? = nil,
		addressProvider: InterfaceAddressProviding? = nil,
		mediaProvider: MediaInfoProviding? = nil,
		gatewayProvider: GatewayProviding? = nil,
		transportProvider: EthernetTransportProviding? = nil,
		settings: AppSettingsProviding? = nil,
		notifier: NotificationDispatching? = nil,
		throughput: (any ThroughputSampling)? = nil,
		usageRecorder: (any UsageTracking)? = nil,
		wifiController: WiFiControlling? = nil,
		handoffOwnership: HandoffOwnershipStoring? = nil,
		logStore: NetworkLogStoring? = nil,
		ping: (any PingProviding)? = nil
	) {
		// Defaults resolve here: parameter defaults evaluate nonisolated.
		self.pathMonitor = pathMonitor ?? SystemPathMonitor()
		self.addressProvider = addressProvider ?? SystemInterfaceAddressProvider()
		self.mediaProvider = mediaProvider ?? SystemMediaInfoProvider()
		self.gatewayProvider = gatewayProvider ?? SystemGatewayProvider()
		self.transportProvider = transportProvider ?? SystemEthernetTransportProvider()
		let resolvedSettings = settings ?? AppSettings()
		self.settings = resolvedSettings
		self.notifier = notifier ?? NotificationDispatcher.shared

		let interval = resolvedSettings.graphInterval
		let traffic = TrafficState(
			throughput: throughput ?? ThroughputMonitor(interval: interval),
			interval: interval
		)
		self.traffic = traffic

		let usage = UsageState(
			recorder: usageRecorder ?? UsageRecorder(interval: resolvedSettings.usageInterval),
			settings: resolvedSettings
		)
		self.usage = usage

		let handoff = HandoffState(
			handoff: EthernetWiFiHandoff(
				wifi: wifiController ?? SystemWiFiController(),
				settings: resolvedSettings,
				ownership: handoffOwnership ?? UserDefaultsHandoffOwnership()
			),
			settings: resolvedSettings
		)
		self.handoff = handoff

		let log = NetworkLogState(store: logStore)
		self.log = log

		let pingState = PingState(service: ping)
		self.ping = pingState
		pingState.onResult = { [weak self] host, result in
			guard let self else {
				return
			}
			self.log.append(
				.ping(target: host, result: result),
				level: result.succeeded ? .info : .warning
			)
		}

		Task {
			await usage.load()
		}
		Task {
			await log.load()
		}

		self.pathMonitor.start(queue: queue) { [weak self] path in
			guard let self else { return }
			Task { @MainActor in
				self.update(from: path)
			}
		}

		// Sampling starts only once it is both wanted and connected.
		traffic.setInterface(interfaceName)
		traffic.setConnected(isConnected == .connected)
		usage.setConnected(isConnected == .connected)

		let settingsBridge = SettingsPolicyBridge(settings: resolvedSettings) { [weak self] change in
			guard let self else {
				return
			}
			self.applySettingsChange(change)
		}
		self.settingsBridge = settingsBridge
		settingsBridge.start()
	}

	// MARK: - Path updates

	private func update(from path: NWPath) {
		pendingPath = PathReading(
			status: PathMonitorHelpers.status(for: path),
			connectionType: PathMonitorHelpers.connectionType(for: path),
			interfaceName: PathMonitorHelpers.interfaceName(for: path)
		)
		guard !isApplyingPath else {
			return
		}
		Task {
			await drainPathUpdates()
		}
	}

	/// Applies readings one at a time, always moving to the newest queued one,
	/// so a slow lookup can't publish state from an older link.
	private func drainPathUpdates() async {
		guard !isApplyingPath else {
			return
		}
		isApplyingPath = true
		defer { isApplyingPath = false }

		while let reading = pendingPath {
			pendingPath = nil
			await apply(
				status: reading.status,
				connectionType: reading.connectionType,
				interfaceName: reading.interfaceName
			)
		}
	}

	/// Applies one path reading. A status or interface change refreshes link
	/// details immediately, bypassing the throttles, so old values can't linger.
	func apply(status newStatus: Status, connectionType newConnectionType: ConnectionType, interfaceName newInterfaceName: String) async {
		let oldInterface = interfaceName
		let oldStatus = isConnected
		// Launch's first reading is not a link event.
		let isFirstReading = previousStatus == nil

		if let previous = previousStatus, newStatus != previous {
			if newStatus == .connected {
				if shouldNotifyConnection {
					notifier.notify(
						title: Strings.connected,
						body: Strings.connectedNotificationBody(
							type: newConnectionType.displayName,
							interface: newInterfaceName))
				}
				log.append(.connected(type: newConnectionType, interface: newInterfaceName))
			} else {
				if shouldNotifyConnection {
					notifier.notify(
						title: Strings.disconnected,
						body: Strings.disconnectedNotificationBody(interface: oldInterface))
				}
				log.append(.disconnected(interface: oldInterface), level: .warning)
			}
		}
		previousStatus = newStatus

		if newStatus == .disconnected {
			traffic.resetRates()
			ping.reset()
		}

		if oldInterface != newInterfaceName {
			traffic.setInterface(newInterfaceName)
			usage.setInterface(newInterfaceName)
			// Forget the old link's baseline so the next reading can't
			// trigger a false "speed downgraded" across interfaces.
			previousSpeed = .unknown
			previousDuplex = .unknown
			// "-" is the offline placeholder, not a real interface handover.
			if !isFirstReading, oldInterface != "-", newInterfaceName != "-" {
				log.append(.interfaceChanged(from: oldInterface, to: newInterfaceName))
			}
		}

		isConnected = newStatus
		connectionType = newConnectionType
		interfaceName = newInterfaceName
		// Both policies follow connectivity: off while offline.
		traffic.setConnected(newStatus == .connected)
		usage.setConnected(newStatus == .connected)

		if oldInterface != newInterfaceName || oldStatus != newStatus {
			lastMediaRefresh = .distantPast
			lastGatewayRefresh = .distantPast
			await refreshAddresses()
			await refreshMediaInfo()
			await refreshGateway()
			await refreshEthernetTransport()
		}

		await handoff.linkDidChange(
			isConnected: newStatus == .connected,
			isEthernet: newConnectionType == .ethernet
		)
		recordHandoffFailure()
	}

	/// Logs only the transition into failure, not every path reading while it lasts.
	private func recordHandoffFailure() {
		let failed = handoff.message != nil
		if failed, !previousHandoffFailed {
			log.append(.wifiHandoffFailed, level: .error)
		}
		previousHandoffFailed = failed
	}

	// MARK: - Wi-Fi hand-off facade

	var wifiHandoffMessage: String? {
		handoff.message
	}

	/// Puts Wi-Fi back when the hand-off is switched off; when switched on,
	/// applies it to the current link right away, so enabling it while already
	/// docked works without waiting for the next plug event.
	func wifiHandoffSettingChanged() async {
		await handoff.settingChanged(
			isConnected: isConnected == .connected,
			isEthernet: connectionType == .ethernet
		)
		recordHandoffFailure()
	}

	/// Last-resort cleanup before the process exits; no async work can finish.
	func prepareForTermination() {
		handoff.prepareForTermination()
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
			hardwarePort = "-"
			return
		}
		let name = interfaceName
		let result = await mediaProvider.fetch(interface: name)
		// Drop the result if the interface changed while the fetch ran.
		guard name == interfaceName else {
			return
		}
		duplexMode = result.duplex
		negotiatedSpeed = result.speed
		hardwarePort = result.hardwarePort ?? "-"

		if previousDuplex != .unknown, duplexMode != .unknown, duplexMode != previousDuplex {
			log.append(
				.duplexChanged(from: previousDuplex, to: duplexMode),
				level: duplexMode == .half ? .warning : .info
			)
		}

		if shouldNotifyHalfDuplex, duplexMode == .half, previousDuplex != .half {
			notifier.notify(
				title: Strings.notifyHalfDuplex,
				body: Strings.halfDuplexNotificationBody)
		}
		previousDuplex = duplexMode

		if previousSpeed != .unknown, negotiatedSpeed != .unknown, negotiatedSpeed != previousSpeed {
			log.append(
				.speedChanged(from: previousSpeed, to: negotiatedSpeed),
				level: negotiatedSpeed.bitsPerSecond < previousSpeed.bitsPerSecond ? .warning : .info
			)
		}

		if shouldNotifySpeedFallback, negotiatedSpeed != .unknown, previousSpeed != .unknown,
		   negotiatedSpeed.bitsPerSecond < previousSpeed.bitsPerSecond {
			notifier.notify(
				title: Strings.speedDowngradedNotificationTitle,
				body: Strings.speedDowngradedNotificationBody(
					interface: interfaceName,
					from: previousSpeed.displayNegotiatingSpeed,
					to: negotiatedSpeed.displayNegotiatingSpeed))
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
		let result = await gatewayProvider.fetch()
		// Drop the result if the link went away while the lookup ran.
		guard isConnected == .connected else {
			return
		}
		gateway = result.isEmpty ? "-" : result
	}

	/// Reads how the link is attached (built-in, USB adapter, dock). Cached per
	/// interface, since the attachment only changes with the interface.
	func refreshEthernetTransport() async {
		guard interfaceName != "-" else {
			ethernetTransport = .unknown
			lastTransportInterface = nil
			return
		}
		guard interfaceName != lastTransportInterface else { return }

		let name = interfaceName
		let result = await transportProvider.transport(forInterface: name)
		// Drop the result if the interface changed while the walk ran.
		guard name == interfaceName else { return }
		lastTransportInterface = name
		ethernetTransport = result
	}

	// MARK: - Settings changes

	/// Re-applies only what a defaults write changed; unrelated keys never reach here.
	private func applySettingsChange(_ change: SettingsPolicyChange) {
		if change.contains(.sampling) {
			traffic.setGraphInterval(settings.graphInterval)
		}
		if change.contains(.usage) {
			usage.policyChanged()
		}
		if change.contains(.wifiHandoff) {
			Task {
				await wifiHandoffSettingChanged()
			}
		}
	}

	// MARK: - Traffic facade

	/// True while the throughput timer is scheduled.
	var isSampling: Bool {
		traffic.isSampling
	}

	/// The menu-bar label shows live rates (metrics mode).
	func setMenuBarNeedsRates(_ needsRates: Bool) {
		traffic.setMenuBarNeedsRates(needsRates)
	}

	/// The popover (and its graph) is open.
	func setPopoverVisible(_ visible: Bool) {
		traffic.setPopoverVisible(visible)
	}

	/// True while the popover is open, so views can avoid building off-screen work.
	var isPopoverVisible: Bool {
		traffic.isPopoverVisible
	}

	func setGraphInterval(_ interval: TimeInterval) {
		traffic.setGraphInterval(interval)
	}

	func stopByteCounter(keepRates: Bool = false) {
		traffic.stopByteCounter(keepRates: keepRates)
	}

	// MARK: - Ping facade

	/// The gateway by default; a valid address from Settings overrides it.
	var pingTarget: String? {
		guard isConnected == .connected else {
			return nil
		}
		return PingTarget.resolve(configured: settings.pingTarget, gateway: gateway).host
	}

	func runPing() {
		guard let target = pingTarget else {
			return
		}
		ping.start(host: target)
	}

	// MARK: - Usage facade

	var isTrackingUsage: Bool {
		usage.isTrackingUsage
	}

	func clearUsageHistory() {
		usage.clear()
	}
}
