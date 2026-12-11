//
//  NetworkMonitorTests.swift
//  Ethernet MonitorTests
//
//  Facade delegation, throttles, notifications, and snapshot.
//

import Foundation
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
		transport: EthernetTransportProviding? = nil,
		settings: AppSettingsProviding? = nil,
		notifier: MockNotifier? = nil,
		wifi: WiFiControlling? = nil,
		ownership: HandoffOwnershipStoring? = nil,
		logStore: MockNetworkLogStore? = nil,
		ping: MockPingService? = nil
	) -> (NetworkMonitor, MockNotifier, MockPathMonitor) {
		// Defaults resolve in-body: parameter defaults evaluate nonisolated.
		let address = address ?? MockInterfaceAddressProvider(ipv4: "192.168.1.10", ipv6: "fe80::1")
		let media = media ?? MockMediaInfoProvider(speed: .thousandBaseT, duplex: .full)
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
			transportProvider: transport ?? MockEthernetTransportProvider(),
			settings: settings,
			notifier: notifier,
			throughput: throughput,
			usageRecorder: UsageRecorder(
				interval: 3600,
				byteProvider: FixedByteProvider(),
				store: MockUsageHistoryStore()
			),
			wifiController: wifi ?? MockWiFiController(),
			handoffOwnership: ownership ?? MockHandoffOwnership(),
			logStore: logStore ?? MockNetworkLogStore(),
			ping: ping ?? MockPingService()
		)
		monitor.stopByteCounter() // Frozen timer keeps tests deterministic.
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

	@Test @MainActor func refreshAddressesDashClears() async {
		let (m, _, _) = makeMonitor()
		m.interfaceName = "-"
		await m.refreshAddresses()
		#expect(m.ipv4Address == "-")
		#expect(m.ipv6Address == "-")
		m.stopByteCounter()
	}

	@Test @MainActor func refreshAddressesMapsProvider() async {
		let (m, _, _) = makeMonitor()
		m.interfaceName = "en0"
		await m.refreshAddresses()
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
			media: MockMediaInfoProvider(speed: .twoPointFiveGBaseT, duplex: .full)
		)
		m.interfaceName = "en7"
		await m.refreshMediaInfo()
		#expect(m.negotiatedSpeed == .twoPointFiveGBaseT)
		#expect(m.duplexMode == .full)
		m.stopByteCounter()
	}

	@Test @MainActor func refreshMediaIsThrottledWithin5s() async {
		let (m, _, _) = makeMonitor(
			media: MockMediaInfoProvider(speed: .thousandBaseT, duplex: .full)
		)
		m.interfaceName = "en7"
		await m.refreshMediaInfo()
		#expect(m.negotiatedSpeed == .thousandBaseT)
		// Mutate behind the throttle's back; the second call must no-op.
		m.negotiatedSpeed = .unknown
		await m.refreshMediaInfo()
		#expect(m.negotiatedSpeed == .unknown) // Still unknown: throttled, not re-fetched.
		m.stopByteCounter()
	}

	@Test @MainActor func halfDuplexNotifiesOnce() async {
		let notifier = MockNotifier()
		let (m, _, _) = makeMonitor(
			media: MockMediaInfoProvider(speed: .hundredBaseTX, duplex: .half),
			settings: MockAppSettings(shouldNotifyHalfDuplex: true),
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
			media: MockMediaInfoProvider(speed: .hundredBaseTX, duplex: .half),
			settings: MockAppSettings(),  // all notifications off
			notifier: notifier
		)
		m.interfaceName = "en7"
		await m.refreshMediaInfo()
		#expect(notifier.count == 0)
		m.stopByteCounter()
	}

	// MARK: - Adapter (hardware port + transport)

	@Test @MainActor func refreshMediaPublishesHardwarePort() async {
		let (m, _, _) = makeMonitor(
			media: MockMediaInfoProvider(speed: .thousandBaseT, duplex: .full, hardwarePort: "USB 10/100/1000 LAN")
		)
		m.interfaceName = "en7"
		await m.refreshMediaInfo()
		#expect(m.hardwarePort == "USB 10/100/1000 LAN")
		m.stopByteCounter()
	}

	@Test @MainActor func refreshMediaWithoutAHardwarePortShowsADash() async {
		let (m, _, _) = makeMonitor(media: MockMediaInfoProvider(speed: .thousandBaseT, duplex: .full))
		m.interfaceName = "en7"
		await m.refreshMediaInfo()
		#expect(m.hardwarePort == "-")
		m.stopByteCounter()
	}

	@Test @MainActor func refreshMediaDashInterfaceClearsHardwarePort() async {
		let (m, _, _) = makeMonitor(
			media: MockMediaInfoProvider(speed: .thousandBaseT, duplex: .full, hardwarePort: "USB 10/100/1000 LAN")
		)
		// Drive the change through apply(): only it resets the media throttle
		// on an interface change, so the "-" branch actually runs.
		await m.apply(status: .connected, connectionType: .ethernet, interfaceName: "en7")
		#expect(m.hardwarePort == "USB 10/100/1000 LAN")
		await m.apply(status: .disconnected, connectionType: .disconnected, interfaceName: "-")
		#expect(m.hardwarePort == "-")
		m.stopByteCounter()
	}

	@Test @MainActor func refreshTransportPublishesResult() async {
		let transport = MockEthernetTransportProvider(
			result: EthernetTransport(kind: .usbAdapter, vendor: "ASIX", product: "AX88179B", pathSpeed: .superSpeed)
		)
		let (m, _, _) = makeMonitor(transport: transport)
		m.interfaceName = "en7"
		await m.refreshEthernetTransport()
		#expect(m.ethernetTransport.kind == .usbAdapter)
		#expect(m.ethernetTransport.product == "AX88179B")
		#expect(m.ethernetTransport.pathSpeed == .superSpeed)
		#expect(transport.requestedInterfaces == ["en7"])
		m.stopByteCounter()
	}

	@Test @MainActor func transportIsReadOncePerInterface() async {
		let transport = MockEthernetTransportProvider(
			result: EthernetTransport(kind: .builtIn, vendor: nil, product: nil, pathSpeed: nil)
		)
		let (m, _, _) = makeMonitor(transport: transport)
		await m.apply(status: .connected, connectionType: .ethernet, interfaceName: "en7")
		// Same interface, new status: the attachment can't have changed.
		await m.apply(status: .disconnected, connectionType: .disconnected, interfaceName: "en7")
		#expect(transport.requestedInterfaces == ["en7"])
		m.stopByteCounter()
	}

	@Test @MainActor func transportResetsWhenTheInterfaceGoesAway() async {
		let transport = MockEthernetTransportProvider(
			result: EthernetTransport(kind: .dock, vendor: nil, product: "TS4", pathSpeed: .high)
		)
		let (m, _, _) = makeMonitor(transport: transport)
		m.interfaceName = "en7"
		await m.refreshEthernetTransport()
		#expect(m.ethernetTransport.kind == .dock)
		m.interfaceName = "-"
		await m.refreshEthernetTransport()
		#expect(m.ethernetTransport == .unknown)
		#expect(transport.requestedInterfaces == ["en7"])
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
		// Regression: media + gateway once shared one 5s clock.
		let (m, _, _) = makeMonitor(gateway: MockGatewayProvider(gateway: "192.168.9.1"))
		m.interfaceName = "en7"
		m.isConnected = .connected
		await m.refreshMediaInfo()
		await m.refreshGateway() // Must still run right after a media refresh.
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
		#expect(m.gateway == "MUTATED") // Throttled, not re-fetched.
		m.stopByteCounter()
	}

	// MARK: - Link changes inside the throttle window

	@Test @MainActor func relinkBypassesMediaAndGatewayThrottles() async {
		let (m, _, _) = makeMonitor(
			media: MockMediaInfoProvider(speed: .twoPointFiveGBaseT, duplex: .full),
			gateway: MockGatewayProvider(gateway: "10.0.0.1")
		)
		await m.apply(status: .connected, connectionType: .ethernet, interfaceName: "en7")
		m.negotiatedSpeed = .unknown
		m.gateway = "MUTATED"
		await m.apply(status: .connected, connectionType: .ethernet, interfaceName: "en8")
		#expect(m.negotiatedSpeed == .twoPointFiveGBaseT)
		#expect(m.gateway == "10.0.0.1")
		m.stopByteCounter()
	}

	@Test @MainActor func disconnectClearsGatewayInsideThrottleWindow() async {
		let (m, _, _) = makeMonitor(gateway: MockGatewayProvider(gateway: "10.0.0.1"))
		await m.apply(status: .connected, connectionType: .ethernet, interfaceName: "en7")
		await m.apply(status: .disconnected, connectionType: .disconnected, interfaceName: "en7")
		#expect(m.gateway == "-")
		m.stopByteCounter()
	}

	// MARK: - Connection notifications

	@Test @MainActor func initialPathReadingDoesNotNotify() async {
		let notifier = MockNotifier()
		let (m, _, _) = makeMonitor(
			settings: MockAppSettings(shouldNotifyConnection: true),
			notifier: notifier
		)
		await m.apply(status: .connected, connectionType: .ethernet, interfaceName: "en7")
		#expect(notifier.count == 0)
		m.stopByteCounter()
	}

	@Test @MainActor func disconnectAfterConnectNotifies() async {
		let notifier = MockNotifier()
		let (m, _, _) = makeMonitor(
			settings: MockAppSettings(shouldNotifyConnection: true),
			notifier: notifier
		)
		await m.apply(status: .connected, connectionType: .ethernet, interfaceName: "en7")
		await m.apply(status: .disconnected, connectionType: .disconnected, interfaceName: "en7")
		#expect(notifier.titles() == ["Disconnected"])
		m.stopByteCounter()
	}

	// MARK: - Wi-Fi hand-off

	@Test @MainActor func ethernetConnectDisablesWiFiWhenEnabled() async {
		let wifi = MockWiFiController()
		let (m, _, _) = makeMonitor(
			settings: MockAppSettings(disableWiFiOnEthernet: true),
			wifi: wifi
		)
		await m.apply(status: .connected, connectionType: .ethernet, interfaceName: "en7")
		#expect(wifi.poweredOn == false)
		m.stopByteCounter()
	}

	@Test @MainActor func ethernetOffRestoresWiFiWhenEnabled() async {
		let wifi = MockWiFiController()
		let (m, _, _) = makeMonitor(
			settings: MockAppSettings(disableWiFiOnEthernet: true),
			wifi: wifi
		)
		await m.apply(status: .connected, connectionType: .ethernet, interfaceName: "en7")
		await m.apply(status: .disconnected, connectionType: .disconnected, interfaceName: "en7")
		#expect(wifi.poweredOn == true)
		m.stopByteCounter()
	}

	@Test @MainActor func wifiUntouchedWhenHandoffDisabled() async {
		let wifi = MockWiFiController()
		let (m, _, _) = makeMonitor(wifi: wifi)
		await m.apply(status: .connected, connectionType: .ethernet, interfaceName: "en7")
		#expect(wifi.setPowerCalls.isEmpty)
		m.stopByteCounter()
	}

	@Test @MainActor func wifiHandoffIgnoresNonEthernetLinks() async {
		let wifi = MockWiFiController()
		let (m, _, _) = makeMonitor(
			settings: MockAppSettings(disableWiFiOnEthernet: true),
			wifi: wifi
		)
		await m.apply(status: .connected, connectionType: .other, interfaceName: "en0")
		#expect(wifi.setPowerCalls.isEmpty)
		m.stopByteCounter()
	}

	@Test @MainActor func enablingTheSettingAppliesToTheCurrentLink() async {
		// The gap that made it look broken: switching the feature on while
		// already docked must act now, not wait for the next plug event.
		let settings = MutableAppSettings(disableWiFiOnEthernet: false)
		let wifi = MockWiFiController()
		let (m, _, _) = makeMonitor(settings: settings, wifi: wifi)
		m.isConnected = .connected
		m.connectionType = .ethernet
		settings.setDisableWiFiOnEthernet(true)
		await m.wifiHandoffSettingChanged()
		#expect(wifi.poweredOn == false)
		m.stopByteCounter()
	}

	@Test @MainActor func disablingTheSettingRestoresWiFi() async {
		let settings = MutableAppSettings(disableWiFiOnEthernet: true)
		let wifi = MockWiFiController()
		let (m, _, _) = makeMonitor(settings: settings, wifi: wifi)
		m.isConnected = .connected
		m.connectionType = .ethernet
		await m.wifiHandoffSettingChanged()
		#expect(wifi.poweredOn == false) // Enabled: Wi-Fi goes off.
		settings.setDisableWiFiOnEthernet(false)
		await m.wifiHandoffSettingChanged()
		#expect(wifi.poweredOn == true) // Disabled: Wi-Fi comes back.
		m.stopByteCounter()
	}

	@Test @MainActor func handoffFailureSurfacesAMessage() async {
		let wifi = MockWiFiController()
		wifi.refuseChanges()
		let (m, _, _) = makeMonitor(
			settings: MockAppSettings(disableWiFiOnEthernet: true),
			wifi: wifi
		)
		await m.apply(status: .connected, connectionType: .ethernet, interfaceName: "en7")
		#expect(m.wifiHandoffMessage != nil)
		m.stopByteCounter()
	}

	@Test @MainActor func restoreWorksAfterRelaunchWhileWired() async {
		// The app relaunched with the radio already off, so it never watched
		// itself disable it; the persisted flag still has to bring it back.
		let wifi = MockWiFiController(poweredOn: false)
		let (m, _, _) = makeMonitor(
			settings: MockAppSettings(disableWiFiOnEthernet: true),
			wifi: wifi,
			ownership: MockHandoffOwnership(hasDisabledWiFi: true)
		)
		await m.apply(status: .connected, connectionType: .ethernet, interfaceName: "en7")
		await m.apply(status: .disconnected, connectionType: .disconnected, interfaceName: "en7")
		#expect(wifi.poweredOn == true)
		m.stopByteCounter()
	}

	@Test @MainActor func terminationRestoresWiFi() async {
		let wifi = MockWiFiController()
		let (m, _, _) = makeMonitor(
			settings: MockAppSettings(disableWiFiOnEthernet: true),
			wifi: wifi
		)
		await m.apply(status: .connected, connectionType: .ethernet, interfaceName: "en7")
		#expect(wifi.poweredOn == false)

		m.prepareForTermination()

		#expect(wifi.poweredOn == true)
		m.stopByteCounter()
	}

	// MARK: - Stale lookups

	@Test @MainActor func staleMediaIsDroppedWhenInterfaceChanges() async {
		let media = CallbackMediaInfoProvider(speed: .twoPointFiveGBaseT, duplex: .full)
		let (m, _, _) = makeMonitor(media: media)
		m.interfaceName = "en7"
		media.onFetch = {
			m.interfaceName = "en9"
		}

		await m.refreshMediaInfo()

		#expect(m.negotiatedSpeed == .unknown)
		#expect(m.duplexMode == .unknown)
		m.stopByteCounter()
	}

	@Test @MainActor func staleGatewayIsDroppedWhenLinkDrops() async {
		let gateway = CallbackGatewayProvider(gateway: "10.0.0.1")
		let (m, _, _) = makeMonitor(gateway: gateway)
		m.isConnected = .connected
		gateway.onFetch = {
			m.isConnected = .disconnected
		}

		await m.refreshGateway()

		#expect(m.gateway == "-")
		m.stopByteCounter()
	}

	// MARK: - Link health

	@Test @MainActor func halfDuplexMarksDegraded() {
		let (m, _, _) = makeMonitor()
		m.duplexMode = .full
		#expect(!m.isLinkDegraded)
		m.duplexMode = .half
		#expect(m.isLinkDegraded)
		m.stopByteCounter()
	}

	// MARK: - Sampling policy

	@Test @MainActor func samplingFollowsVisibility() async {
		let (m, _, _) = makeMonitor()
		await m.apply(status: .connected, connectionType: .ethernet, interfaceName: "en7")
		m.setMenuBarNeedsRates(true)
		#expect(m.isSampling)
		m.setMenuBarNeedsRates(false)
		#expect(!m.isSampling)
		m.setPopoverVisible(true)
		#expect(m.isSampling)
		#expect(m.isPopoverVisible)
		m.setPopoverVisible(false)
		#expect(!m.isSampling)
		#expect(!m.isPopoverVisible)
		m.stopByteCounter()
	}

	@Test @MainActor func samplingOffWhileDisconnected() {
		let (m, _, _) = makeMonitor()
		m.setMenuBarNeedsRates(true)
		#expect(!m.isSampling)
		m.stopByteCounter()
	}

	// MARK: - Usage tracking

	@Test @MainActor func usageTrackingStartsOnlyWhenConnectedAndEnabled() async {
		let (m, _, _) = makeMonitor(settings: MockAppSettings(trackUsageHistory: true))
		await m.apply(status: .connected, connectionType: .ethernet, interfaceName: "en7")
		#expect(m.isTrackingUsage)
		await m.apply(status: .disconnected, connectionType: .disconnected, interfaceName: "-")
		#expect(!m.isTrackingUsage)
		m.stopByteCounter()
	}

	@Test @MainActor func usageTrackingOffByDefaultInMocks() async {
		let (m, _, _) = makeMonitor()
		await m.apply(status: .connected, connectionType: .ethernet, interfaceName: "en7")
		#expect(!m.isTrackingUsage)
		m.stopByteCounter()
	}

	@Test @MainActor func clearUsageHistoryEmptiesTheFacade() {
		let (m, _, _) = makeMonitor()
		m.usage.history = UsageHistory(
			days: [UsageDay(day: .now, downloaded: 1, uploaded: 2)]
		)
		m.clearUsageHistory()
		#expect(m.usageHistory.isEmpty)
		m.stopByteCounter()
	}

	// MARK: - Published state / counters

	@Test @MainActor func publishedStateMirrorsAssignment() {
		let (m, _, _) = makeMonitor()
		m.connectionType = .ethernet
		m.isConnected = .connected
		m.ipv4Address = "1.2.3.4"
		m.ipv6Address = "::1"
		m.gateway = "1.2.3.1"
		m.duplexMode = .full
		m.negotiatedSpeed = .thousandBaseT
		#expect(m.connectionType == .ethernet)
		#expect(m.isConnected == .connected)
		#expect(m.ipv4Address == "1.2.3.4")
		#expect(m.gateway == "1.2.3.1")
		#expect(m.duplexMode == .full)
		#expect(m.negotiatedSpeed == .thousandBaseT)
		m.stopByteCounter()
	}

	@Test @MainActor func counterLifecycleDoesNotCrash() async {
		let (m, _, _) = makeMonitor()
		await m.apply(status: .connected, connectionType: .ethernet, interfaceName: "en7")
		m.setGraphInterval(1.0)
		#expect(m.isSampling)
		#expect(m.rateHistory.isEmpty) // No ticks yet: the restarted timer hasn't fired.
		m.setMenuBarNeedsRates(false)
		#expect(!m.isSampling)
		#expect(m.downloadRate == 0)
		m.stopByteCounter()
	}

	// MARK: - Network log and ping

	@Test @MainActor func applyRecordsConnectionEvents() async {
		let (m, _, _) = makeMonitor()
		await m.log.load()
		// The first reading only establishes the baseline.
		await m.apply(status: .disconnected, connectionType: .disconnected, interfaceName: "-")
		await m.apply(status: .connected, connectionType: .ethernet, interfaceName: "en0")
		await m.apply(status: .disconnected, connectionType: .disconnected, interfaceName: "-")

		#expect(m.log.entries.count == 2)
		#expect(m.log.entries.contains { $0.event == .disconnected(interface: "en0") })
		#expect(m.log.entries.contains { entry in
			if case .connected(let type, let interface) = entry.event {
				return type == .ethernet && interface == "en0"
			}
			return false
		})
		m.stopByteCounter()
	}

	@Test @MainActor func applyRecordsInterfaceChange() async {
		let (m, _, _) = makeMonitor()
		await m.log.load()
		await m.apply(status: .disconnected, connectionType: .disconnected, interfaceName: "-")
		await m.apply(status: .connected, connectionType: .ethernet, interfaceName: "en0")
		await m.apply(status: .connected, connectionType: .ethernet, interfaceName: "en7")

		#expect(m.log.entries.contains { $0.event == .interfaceChanged(from: "en0", to: "en7") })
		m.stopByteCounter()
	}

	@Test @MainActor func identicalReadingsDoNotDuplicateEvents() async {
		let (m, _, _) = makeMonitor()
		await m.log.load()
		await m.apply(status: .disconnected, connectionType: .disconnected, interfaceName: "-")
		await m.apply(status: .connected, connectionType: .ethernet, interfaceName: "en0")
		await m.apply(status: .connected, connectionType: .ethernet, interfaceName: "en0")

		#expect(m.log.entries.count == 1)
		m.stopByteCounter()
	}

	@Test @MainActor func pingTargetNeedsAConnectedLinkAndGateway() {
		let (m, _, _) = makeMonitor()
		m.isConnected = .connected
		m.gateway = "192.168.1.1"
		#expect(m.pingTarget == "192.168.1.1")

		m.gateway = "-"
		#expect(m.pingTarget == nil)

		m.gateway = "192.168.1.1"
		m.isConnected = .disconnected
		#expect(m.pingTarget == nil)
		m.stopByteCounter()
	}

	@Test @MainActor func pingTargetUsesConfiguredAddress() {
		let (m, _, _) = makeMonitor(settings: MockAppSettings(pingTarget: "1.1.1.1"))
		m.isConnected = .connected
		m.gateway = "192.168.1.1"
		#expect(m.pingTarget == "1.1.1.1")
		m.stopByteCounter()
	}

	@Test @MainActor func invalidConfiguredTargetDisablesPing() {
		let (m, _, _) = makeMonitor(settings: MockAppSettings(pingTarget: "-f"))
		m.isConnected = .connected
		m.gateway = "192.168.1.1"
		#expect(m.pingTarget == nil)
		m.stopByteCounter()
	}

	@Test @MainActor func runPingUsesConfiguredAddress() async {
		let ping = MockPingService()
		let (m, _, _) = makeMonitor(
			settings: MockAppSettings(pingTarget: "example.com"),
			ping: ping
		)
		m.isConnected = .connected
		m.gateway = "192.168.1.1"
		await m.log.load()

		m.runPing()
		await m.ping.waitForRun()

		#expect(ping.requestedHosts == ["example.com"])
		m.stopByteCounter()
	}

	@Test @MainActor func runPingTargetsGatewayAndLogsResult() async {
		let ping = MockPingService()
		let (m, _, _) = makeMonitor(ping: ping)
		m.isConnected = .connected
		m.gateway = "192.168.1.1"
		await m.log.load()

		m.runPing()
		await m.ping.waitForRun()

		#expect(ping.requestedHosts == ["192.168.1.1"])
		#expect(m.log.entries.count == 1)
		if let event = m.log.entries.first?.event,
		   case .ping(let target, let result) = event {
			#expect(target == "192.168.1.1")
			#expect(result.succeeded)
		} else {
			Issue.record("Expected a ping log entry")
		}
		m.stopByteCounter()
	}

	@Test @MainActor func runPingWithoutGatewayDoesNothing() async {
		let ping = MockPingService()
		let (m, _, _) = makeMonitor(ping: ping)
		m.isConnected = .connected
		m.gateway = "-"
		await m.log.load()

		m.runPing()
		await m.ping.waitForRun()

		#expect(ping.requestedHosts.isEmpty)
		#expect(m.log.entries.isEmpty)
		m.stopByteCounter()
	}

	@Test @MainActor func disconnectResetsPingState() async {
		let (m, _, _) = makeMonitor()
		m.isConnected = .connected
		m.gateway = "192.168.1.1"
		m.runPing()
		await m.ping.waitForRun()
		#expect(m.ping.lastResult != nil)

		await m.apply(status: .disconnected, connectionType: .disconnected, interfaceName: "-")

		#expect(m.ping.lastResult == nil)
		#expect(m.ping.phase == .idle)
		m.stopByteCounter()
	}
}

/// Provider that lets a test act between the fetch starting and returning.
private nonisolated final class CallbackMediaInfoProvider: MediaInfoProviding, @unchecked Sendable {
	private let result: MediaInfo
	var onFetch: (() -> Void)?

	init(speed: NegotiatingSpeed, duplex: DuplexMode) {
		result = MediaInfo(speed: speed, duplex: duplex, hardwarePort: nil)
	}

	func fetch(interface: String) async -> MediaInfo {
		onFetch?()
		return result
	}

	func parse(_ output: String) -> (speed: String?, duplex: String?, hardwarePort: String?) {
		(nil, nil, nil)
	}

	func duplexEnum(from raw: String?) -> DuplexMode {
		.unknown
	}

	func speedEnum(from raw: String?) -> NegotiatingSpeed {
		.unknown
	}
}

/// Gateway provider that lets a test change link state mid-fetch.
private nonisolated final class CallbackGatewayProvider: GatewayProviding, @unchecked Sendable {
	private let gateway: String
	var onFetch: (() -> Void)?

	init(gateway: String) {
		self.gateway = gateway
	}

	func fetch() async -> String {
		onFetch?()
		return gateway
	}

	func parse(_ output: String) -> String {
		gateway
	}
}
