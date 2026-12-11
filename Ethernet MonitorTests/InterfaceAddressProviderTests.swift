//
//  InterfaceAddressProviderTests.swift
//  Ethernet MonitorTests
//
//  System lookup sanity plus mock behavior.
//

import Testing
@testable import Ethernet_Monitor

@Suite("InterfaceAddressProvider")
struct InterfaceAddressProviderTests {
	@Test func unknownInterfaceReturnsNil() {
		let (v4, v6) = SystemInterfaceAddressProvider.ipAddress(for: "definitely-not-an-interface-xyz")
		#expect(v4 == nil)
		#expect(v6 == nil)
	}

	@Test func loopbackHasAnAddress() {
		// lo0 always exists on macOS (127.0.0.1 and/or ::1).
		let (v4, v6) = SystemInterfaceAddressProvider.ipAddress(for: "lo0")
		#expect(v4 != nil || v6 != nil)
		if let v4 {
			#expect(v4 == "127.0.0.1")
		}
	}

	@Test func ipv6HasNoScopeSuffix() {
		let ( (_, v6)) = SystemInterfaceAddressProvider.ipAddress(for: "lo0")
		if let v6 {
			#expect(!v6.contains("%"))
		}
	}

	@Test func mockPassthrough() async {
		let m = MockInterfaceAddressProvider(ipv4: "192.168.1.10", ipv6: "fe80::1")
		let got = await m.ipAddress(for: "en0")
		#expect(got.ipv4 == "192.168.1.10")
		#expect(got.ipv6 == "fe80::1")
	}

	@Test @MainActor func mockNilMapsToDashInFacade() async {
		let monitor = NetworkMonitor(
			pathMonitor: MockPathMonitor(),
			addressProvider: MockInterfaceAddressProvider(ipv4: nil, ipv6: nil),
			settings: MockAppSettings(),
			throughput: ThroughputMonitor(interval: 60),
			usageRecorder: UsageRecorder(
				interval: 3600,
				byteProvider: FixedByteProvider(),
				store: MockUsageHistoryStore()
			),
			logStore: MockNetworkLogStore(),
			ping: MockPingService()
		)
		monitor.interfaceName = "en0"
		await monitor.refreshAddresses()
		#expect(monitor.ipv4Address == "-")
		#expect(monitor.ipv6Address == "-")
		monitor.stopByteCounter()
	}
}
