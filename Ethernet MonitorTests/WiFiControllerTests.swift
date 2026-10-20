//
//  WiFiControllerTests.swift
//  Ethernet MonitorTests
//
//  CoreWLAN controller behavior that does not need a real radio.
//

import Foundation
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

	@Test func readsPowerOffTheMainThread() async {
		let wasMain = SendableBox(true)
		let controller = SystemWiFiController(wifiInterface: {
			wasMain.value = Thread.isMainThread
			return nil
		})

		let powered = await controller.isPoweredOn()

		#expect(powered == nil)
		#expect(!wasMain.value)
	}

	@Test func changesPowerOffTheMainThread() async {
		let wasMain = SendableBox(true)
		let controller = SystemWiFiController(wifiInterface: {
			wasMain.value = Thread.isMainThread
			return nil
		})

		let result = await controller.setPowered(false)

		#expect(result == .noWiFiHardware)
		#expect(!wasMain.value)
	}
}
