//
//  WiFiControllerTests.swift
//  Ethernet MonitorTests
//
//  CoreWLAN controller behavior that does not need a real radio.
//

import Testing
@testable import Ethernet_Monitor

@Suite("WiFiController")
struct WiFiControllerTests {
	@Test func noWiFiHardwareReadsAsUnknown() async {
		let controller = SystemWiFiController(wifiInterface: { nil })
		#expect(await controller.isPoweredOn() == nil)
	}

	@Test func noWiFiHardwareReportsNoHardware() async {
		let controller = SystemWiFiController(wifiInterface: { nil })
		#expect(await controller.setPowered(false) == .noWiFiHardware)
		#expect(await controller.setPowered(true) == .noWiFiHardware)
	}
}
