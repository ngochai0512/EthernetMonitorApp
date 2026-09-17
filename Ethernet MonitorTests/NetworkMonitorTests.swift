//
//  NetworkMonitorTests.swift
//  Ethernet MonitorTests
//

import Testing
@testable import Ethernet_Monitor

@Suite("NetworkMonitor Facade", .serialized)
struct NetworkMonitorTests {
	// MARK: - Helpers

	@MainActor
	private func makeMonitor(
		address: InterfaceAddressProviding? = nil,
		media: MediaInfoProviding? = nil,
		gateway: GatewayProviding? = nil,
		settings: AppSettingsProviding? = nil,
		notifier: MockNotifier? = nil
	) -> (NetworkMonitor, MockNotifier, MockPathMonitor) {
		// NOTE: defaults are resolved here (not as parameter defaults)
		// because default-argument values evaluate in a nonisolated
		// context, while these inits are MainActor-isolated.
		let address = address ?? MockInterfaceAddressProvider(ipv4: "192.168.1.10", ipv6: "fe80::1")
		let media = media ?? MockMediaInfoProvider(result: (.thousandBaseT, .full))
		let gateway = gateway ?? MockGatewayProvider(gateway: "192.168.1.1")
		let settings = settings ?? MockAppSettings()
		let notifier = notifier ?? MockNotifier()
		let path = MockPathMonitor()
		let throughput = ThroughputMonitor(interval: 60, byteProvider: FixedByteProvider())
		let monitor = NetworkMonitor(
			pathMonitor: path,
			addressProvider: address,
			mediaProvider: media,
			gatewayProvider: gateway,
			settings: settings,
			notifier: notifier,
			throughput: throughput
		)
		monitor.stopByteCounter()  // freeze timer for determinism
		return (monitor, notifier, path)
	}

	// MARK: - Init

	@Test @MainActor func startsDisconnectedWithPlaceholders() {
		let (m, _, path) = makeMonitor()
		#expect(m.isConnected == .disconnected)
		#expect(m.interfaceName == "-")
		#expect(m.ipv4Address == "-")
		#expect(m.gateway == "-")
		#expect(m.negotiatedSpeed == .unknown)
		#expect(m.duplexMode == .unknown)
		#expect(path.startCount == 1)
		m.stopByteCounter()
	}

	// MARK: - Addresses

	@Test @MainActor func refreshAddressesDashClears() {
		let (m, _, _) = makeMonitor()
		m.interfaceName = "-"
		m.refreshAddresses()
		#expect(m.ipv4Address == "-")
		#expect(m.ipv6Address == "-")
		m.stopByteCounter()
	}

	@Test @MainActor func refreshAddressesMapsProvider() {
		let (m, _, _) = makeMonitor()
		m.interfaceName = "en0"
		m.refreshAddresses()
		#expect(m.ipv4Address == "192.168.1.10")
		#expect(m.ipv6Address == "fe80::1")
		m.stopByteCounter()
	}

	// MARK: - Media

	@Test @MainActor func refreshMediaDashYieldsUnknown() async {
		let (m, _, _) = makeMonitor()
		m.interfaceName = "-"
		await m.refreshMediaInfo()
		#expect(m.duplexMode == .unknown)
		#expect(m.negotiatedSpeed == .unknown)
		m.stopByteCounter()
	}

	@Test @MainActor func refreshMediaMapsProvider() async {
		let (m, _, _) = makeMonitor(
			media: MockMediaInfoProvider(result: (.twoPointFiveGBaseT, .full))
		)
		m.interfaceName = "en7"
		await m.refreshMediaInfo()
		#expect(m.negotiatedSpeed == .twoPointFiveGBaseT)
		#expect(m.duplexMode == .full)
		m.stopByteCounter()
	}

	@Test @MainActor func refreshMediaIsThrottledWithin5s() async {
		let (m, _, _) = makeMonitor(
			media: MockMediaInfoProvider(result: (.thousandBaseT, .full))
		)
		m.interfaceName = "en7"
		await m.refreshMediaInfo()
		#expect(m.negotiatedSpeed == .thousandBaseT)
		// Mutate state behind throttle's back; second call must be a no-op
		m.negotiatedSpeed = .unknown
		await m.refreshMediaInfo()
		#expect(m.negotiatedSpeed == .unknown)  // still unknown => throttled, not re-fetched
		m.stopByteCounter()
	}

	@Test @MainActor func halfDuplexNotifiesOnce() async {
		let notifier = MockNotifier()
		let (m, _, _) = makeMonitor(
			media: MockMediaInfoProvider(result: (.hundredBaseTX, .half)),
			settings: MockAppSettings(
				enableNotifications: true,
				notifyConnection: false,
				notifyHalfDuplex: true,
				notifySpeedFallback: false
			),
			notifier: notifier
		)
		m.interfaceName = "en7"
		await m.refreshMediaInfo()
		#expect(notifier.titles().contains("Half-duplex detected"))
		m.stopByteCounter()
	}

	@Test @MainActor func halfDuplexSilentWhenDisabled() async {
		let notifier = MockNotifier()
		let (m, _, _) = makeMonitor(
			media: MockMediaInfoProvider(result: (.hundredBaseTX, .half)),
			settings: MockAppSettings(),  // all notifications off
			notifier: notifier
		)
		m.interfaceName = "en7"
		await m.refreshMediaInfo()
		#expect(notifier.count == 0)
		m.stopByteCounter()
	}

	// MARK: - Gateway (incl. throttle-independence regression)

	@Test @MainActor func refreshGatewayDisconnectedYieldsDash() async {
		let (m, _, _) = makeMonitor()
		m.isConnected = .disconnected
		await m.refreshGateway()
		#expect(m.gateway == "-")
		m.stopByteCounter()
	}

	@Test @MainActor func refreshGatewayConnectedMapsProvider() async {
		let (m, _, _) = makeMonitor(gateway: MockGatewayProvider(gateway: "10.0.0.1"))
		m.isConnected = .connected
		await m.refreshGateway()
		#expect(m.gateway == "10.0.0.1")
		m.stopByteCounter()
	}

	@Test @MainActor func gatewayNotStarvedByMediaRefresh() async {
		// Regression: media + gateway used to share one 5s clock.
		let (m, _, _) = makeMonitor(gateway: MockGatewayProvider(gateway: "192.168.9.1"))
		m.interfaceName = "en7"
		m.isConnected = .connected
		await m.refreshMediaInfo()
		await m.refreshGateway()  // must still run despite media refresh just now
		#expect(m.gateway == "192.168.9.1")
		m.stopByteCounter()
	}

	@Test @MainActor func refreshGatewayThrottledWithin5s() async {
		let (m, _, _) = makeMonitor(gateway: MockGatewayProvider(gateway: "10.9.9.9"))
		m.isConnected = .connected
		await m.refreshGateway()
		#expect(m.gateway == "10.9.9.9")
		m.gateway = "MUTATED"
		await m.refreshGateway()
		#expect(m.gateway == "MUTATED")  // throttled, not re-fetched
		m.stopByteCounter()
	}

	// MARK: - Snapshot / recording / counters

	@Test @MainActor func snapshotMirrorsState() {
		let (m, _, _) = makeMonitor()
		m.connectionType = .ethernet
		m.isConnected = .connected
		m.ipv4Address = "1.2.3.4"
		m.ipv6Address = "::1"
		m.gateway = "1.2.3.1"
		m.duplexMode = .full
		m.negotiatedSpeed = .thousandBaseT
		let snap = m.snapshot()
		#expect(snap.connectionType == .ethernet)
		#expect(snap.isConnected == .connected)
		#expect(snap.ipv4Address == "1.2.3.4")
		#expect(snap.gateway == "1.2.3.1")
		#expect(snap.duplexMode == .full)
		#expect(snap.negotiatedSpeed == .thousandBaseT)
		m.stopByteCounter()
	}

	@Test @MainActor func startRateRecordingSeedsOnce() {
		let (m, _, _) = makeMonitor()
		#expect(m.rateHistory.isEmpty)
		m.startRateRecording()
		#expect(m.rateHistory.count == 1)
		m.startRateRecording()
		#expect(m.rateHistory.count == 1)  // no duplicate seed
		m.stopRateRecording()
		m.stopByteCounter()
	}

	@Test @MainActor func counterLifecycleDoesNotCrash() {
		let (m, _, _) = makeMonitor()
		m.setGraphInterval(1.0)
		m.startByteCounter(interval: 1.0, resetHistory: true)
		#expect(m.rateHistory.isEmpty)  // no ticks yet on 60s-frozen... restarted at 1s, still no tick
		m.stopByteCounter(keepRates: true)
		m.stopByteCounter()
		#expect(m.downloadRate == 0)
	}
}
