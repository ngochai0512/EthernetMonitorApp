//
//  EthernetWiFiHandoffTests.swift
//  Ethernet MonitorTests
//
//  Wi-Fi hand-off decisions: transitions only, restore only what we changed.
//

import Testing
@testable import Ethernet_Monitor

@Suite("Ethernet Wi-Fi handoff")
@MainActor
struct EthernetWiFiHandoffTests {
	private func makeHandoff(
		poweredOn: Bool? = true,
		featureEnabled: Bool = true
	) -> (EthernetWiFiHandoff, MockWiFiController) {
		let wifi = MockWiFiController(poweredOn: poweredOn)
		let settings = MockAppSettings(disableWiFiOnEthernet: featureEnabled)
		return (EthernetWiFiHandoff(wifi: wifi, settings: settings), wifi)
	}

	@Test func ethernetConnectTurnsWiFiOff() async {
		let (handoff, wifi) = makeHandoff()
		await handoff.linkDidChange(isConnected: true, isEthernet: true)
		#expect(wifi.poweredOn == false)
		#expect(wifi.setPowerCalls == [false])
	}

	@Test func featureOffLeavesWiFiAlone() async {
		let (handoff, wifi) = makeHandoff(featureEnabled: false)
		await handoff.linkDidChange(isConnected: true, isEthernet: true)
		#expect(wifi.poweredOn == true)
		#expect(wifi.setPowerCalls.isEmpty)
	}

	@Test func wifiLinkDoesNotTurnWiFiOff() async {
		let (handoff, wifi) = makeHandoff()
		await handoff.linkDidChange(isConnected: true, isEthernet: false)
		#expect(wifi.poweredOn == true)
		#expect(wifi.setPowerCalls.isEmpty)
	}

	@Test func ethernetGoneRestoresWiFi() async {
		let (handoff, wifi) = makeHandoff()
		await handoff.linkDidChange(isConnected: true, isEthernet: true)
		await handoff.linkDidChange(isConnected: false, isEthernet: false)
		#expect(wifi.poweredOn == true)
		#expect(wifi.setPowerCalls == [false, true])
	}

	@Test func alreadyOffIsNeverRestored() async {
		let (handoff, wifi) = makeHandoff(poweredOn: false)
		await handoff.linkDidChange(isConnected: true, isEthernet: true)
		await handoff.linkDidChange(isConnected: false, isEthernet: false)
		// We never turned it off, so we must not turn it on.
		#expect(wifi.poweredOn == false)
		#expect(wifi.setPowerCalls.isEmpty)
	}

	@Test func manualReEnableIsNotFought() async {
		let (handoff, wifi) = makeHandoff()
		await handoff.linkDidChange(isConnected: true, isEthernet: true)
		wifi.simulateUserTurnedOn()
		await handoff.linkDidChange(isConnected: true, isEthernet: true)
		#expect(wifi.poweredOn == true)
		#expect(wifi.setPowerCalls == [false])
	}

	@Test func repeatedConnectEventsDisableOnce() async {
		let (handoff, wifi) = makeHandoff()
		await handoff.linkDidChange(isConnected: true, isEthernet: true)
		await handoff.linkDidChange(isConnected: true, isEthernet: true)
		#expect(wifi.setPowerCalls == [false])
	}

	@Test func noWiFiHardwareIsANoOp() async {
		let (handoff, wifi) = makeHandoff(poweredOn: nil)
		await handoff.linkDidChange(isConnected: true, isEthernet: true)
		await handoff.linkDidChange(isConnected: false, isEthernet: false)
		#expect(wifi.setPowerCalls.isEmpty)
	}

	@Test func failedDisableIsReportedAndNotRemembered() async {
		let (handoff, wifi) = makeHandoff()
		wifi.refuseChanges()
		await handoff.linkDidChange(isConnected: true, isEthernet: true)
		#expect(wifi.poweredOn == true) // Unchanged: the change failed.
		#expect(handoff.lastFailure != nil)
		// Nothing was disabled, so going away must not switch Wi-Fi on.
		wifi.stopRefusingChanges()
		await handoff.linkDidChange(isConnected: false, isEthernet: false)
		#expect(wifi.setPowerCalls.isEmpty)
	}

	@Test func failedRestoreKeepsTryingAndKeepsTheMessage() async {
		let (handoff, wifi) = makeHandoff()
		await handoff.linkDidChange(isConnected: true, isEthernet: true)
		wifi.refuseChanges()
		await handoff.linkDidChange(isConnected: false, isEthernet: false)
		#expect(handoff.lastFailure != nil)
		wifi.stopRefusingChanges()
		await handoff.linkDidChange(isConnected: false, isEthernet: false)
		#expect(wifi.poweredOn == true)
		#expect(handoff.lastFailure == nil)
	}

	@Test func restoreIfNeededSkipsWhenWeDidNotDisable() async {
		let (handoff, wifi) = makeHandoff()
		await handoff.restoreIfNeeded()
		#expect(wifi.setPowerCalls.isEmpty)
	}

	@Test func restoreIfNeededPutsWiFiBack() async {
		let (handoff, wifi) = makeHandoff()
		await handoff.linkDidChange(isConnected: true, isEthernet: true)
		await handoff.restoreIfNeeded()
		#expect(wifi.poweredOn == true)
		#expect(wifi.setPowerCalls == [false, true])
	}
}
