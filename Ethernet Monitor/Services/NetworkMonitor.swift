//
//  NetworkMonitor.swift
//  Ethernet Monitor
//
//  Observable facade over the network services; publishes link state.
//
//  Created by Ngọc Hải on 17/8/26.
//

import Foundation
import AppKit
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
	private let throughput: ThroughputMonitor
	private let usageRecorder: UsageRecorder
	private let wifiHandoff: EthernetWiFiHandoff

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

	// Throughput — mirrored from ThroughputMonitor for Observation
	var downloadRate: Double = 0   // bytes/sec
	var uploadRate: Double = 0
	var rateHistory: [RateSample] = []

	// Usage recap — mirrored from UsageRecorder for Observation.
	var usageHistory = UsageHistory()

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
	/// Transport is cached per interface: it can't change without one.
	@ObservationIgnored private var lastTransportInterface: String?
	/// Newest path reading waiting for the in-flight apply to finish.
	@ObservationIgnored private var pendingPath: PathReading?
	@ObservationIgnored private var isApplyingPath = false
	@ObservationIgnored private var terminateObserver: NSObjectProtocol?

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
		throughput: ThroughputMonitor? = nil,
		usageRecorder: UsageRecorder? = nil,
		wifiController: WiFiControlling? = nil,
		handoffOwnership: HandoffOwnershipStoring? = nil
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
		self.wifiHandoff = EthernetWiFiHandoff(
			wifi: wifiController ?? SystemWiFiController(),
			settings: resolvedSettings,
			ownership: handoffOwnership ?? UserDefaultsHandoffOwnership()
		)

		let interval = resolvedSettings.graphInterval
		self.graphInterval = interval
		let monitor = throughput ?? ThroughputMonitor(interval: interval)
		self.throughput = monitor

		let usage = usageRecorder ?? UsageRecorder(interval: resolvedSettings.usageInterval)
		self.usageRecorder = usage
		// Same mirroring contract as throughput; the recorder fires on the
		// main run loop.
		usage.onChange = { [weak self] in
			guard let self else { return }
			MainActor.assumeIsolated {
				self.syncUsageHistory()
			}
		}
		self.usageHistory = usage.history

		// Mirror throughput rates into published state.
		// [weak self] avoids a monitor → onUpdate → monitor retain cycle.
		// onUpdate fires on the main run loop, so no actor hop is needed.
		monitor.onUpdate = { [weak self] in
			guard let self else { return }
			MainActor.assumeIsolated {
				self.syncThroughput()
			}
		}

		Task {
			await usage.load()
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

		terminateObserver = NotificationCenter.default.addObserver(
			forName: NSApplication.willTerminateNotification,
			object: nil,
			queue: nil
		) { [weak self] _ in
			MainActor.assumeIsolated {
				self?.prepareForTermination()
			}
		}
	}

	// The terminate observer is the one resource the facade owns.
	deinit {
		if let terminateObserver {
			NotificationCenter.default.removeObserver(terminateObserver)
		}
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

		if let previous = previousStatus, newStatus != previous {
			if newStatus == .connected {
				if shouldNotifyConnection {
					notifier.notify(
						title: Strings.connected,
						body: Strings.connectedNotificationBody(
							type: newConnectionType.displayName,
							interface: newInterfaceName))
				}
			} else {
				if shouldNotifyConnection {
					notifier.notify(
						title: Strings.disconnected,
						body: Strings.disconnectedNotificationBody(interface: oldInterface))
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
			usageRecorder.setInterface(newInterfaceName)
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
			await refreshEthernetTransport()
		}

		await wifiHandoff.linkDidChange(
			isConnected: newStatus == .connected,
			isEthernet: newConnectionType == .ethernet
		)
		syncWiFiHandoffMessage()
	}

	// MARK: - Wi-Fi hand-off

	/// Set when the hand-off could not do what it tried to do.
	var wifiHandoffMessage: String?

	/// Puts Wi-Fi back when the hand-off is switched off; when switched on,
	/// applies it to the current link right away, so enabling it while already
	/// docked works without waiting for the next plug event.
	func wifiHandoffSettingChanged() async {
		if settings.disableWiFiOnEthernet {
			await wifiHandoff.linkDidChange(
				isConnected: isConnected == .connected,
				isEthernet: connectionType == .ethernet
			)
		} else {
			await wifiHandoff.restoreIfNeeded()
		}
		syncWiFiHandoffMessage()
	}

	/// Last-resort cleanup before the process exits; no async work can finish.
	func prepareForTermination() {
		wifiHandoff.restoreSynchronouslyIfNeeded()
		syncWiFiHandoffMessage()
	}

	private func syncWiFiHandoffMessage() {
		wifiHandoffMessage = wifiHandoff.lastFailure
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

		if shouldNotifyHalfDuplex, duplexMode == .half, previousDuplex != .half {
			notifier.notify(
				title: Strings.notifyHalfDuplex,
				body: Strings.halfDuplexNotificationBody)
		}
		previousDuplex = duplexMode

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
		applyUsageTracking()
	}

	/// History sampling is independent of visibility: it runs whenever the
	/// link is up and the user has left tracking on.
	private func applyUsageTracking() {
		let shouldTrack = settings.trackUsageHistory && isConnected == .connected
		if shouldTrack {
			usageRecorder.start(interval: settings.usageInterval)
		} else {
			usageRecorder.stop()
		}
	}

	// MARK: - Usage recap facade

	var isTrackingUsage: Bool {
		usageRecorder.isRunning
	}

	/// Apply a change to the tracking toggle or interval immediately.
	func usageTrackingSettingChanged() {
		applyUsageTracking()
	}

	func clearUsageHistory() {
		usageRecorder.clear()
		syncUsageHistory()
	}

	private func syncUsageHistory() {
		usageHistory = usageRecorder.history
	}

	// MARK: - Throughput facade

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
