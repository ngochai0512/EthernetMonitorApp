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
		featureEnabled: Bool = true,
		ownership: MockHandoffOwnership? = nil
	) -> (EthernetWiFiHandoff, MockWiFiController) {
		let wifi = MockWiFiController(poweredOn: poweredOn)
		let settings = MockAppSettings(disableWiFiOnEthernet: featureEnabled)
		// Defaults resolve in-body: parameter defaults evaluate nonisolated.
		let ownership = ownership ?? MockHandoffOwnership()
		return (EthernetWiFiHandoff(wifi: wifi, settings: settings, ownership: ownership), wifi)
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

	// MARK: - Ownership survives a relaunch

	@Test func disablePersistsOwnership() async {
		let ownership = MockHandoffOwnership()
		let (handoff, _) = makeHandoff(ownership: ownership)
		await handoff.linkDidChange(isConnected: true, isEthernet: true)
		#expect(ownership.didDisableWiFi)
	}

	@Test func restoreClearsPersistedOwnership() async {
		let ownership = MockHandoffOwnership(hasDisabledWiFi: true)
		let (handoff, wifi) = makeHandoff(poweredOn: false, ownership: ownership)
		await handoff.linkDidChange(isConnected: false, isEthernet: false)
		#expect(wifi.poweredOn == true)
		#expect(!ownership.didDisableWiFi)
	}

	@Test func restoresTheRadioAPreviousLaunchSwitchedOff() async {
		// Relaunched while docked with the radio already off. This session never
		// watched itself disable it, but the persisted flag still owes a restore.
		let ownership = MockHandoffOwnership(hasDisabledWiFi: true)
		let (handoff, wifi) = makeHandoff(poweredOn: false, ownership: ownership)
		await handoff.linkDidChange(isConnected: true, isEthernet: true)
		#expect(wifi.setPowerCalls.isEmpty) // Still wired: leave it off.
		await handoff.linkDidChange(isConnected: false, isEthernet: false)
		#expect(wifi.poweredOn == true)
	}

	@Test func restoreIfNeededHonoursPersistedOwnership() async {
		// The setting switched off right after such a relaunch.
		let ownership = MockHandoffOwnership(hasDisabledWiFi: true)
		let (handoff, wifi) = makeHandoff(poweredOn: false, ownership: ownership)
		await handoff.restoreIfNeeded()
		#expect(wifi.poweredOn == true)
	}

	// MARK: - Termination

	@Test func synchronousRestorePutsWiFiBack() async {
		let (handoff, wifi) = makeHandoff()
		await handoff.linkDidChange(isConnected: true, isEthernet: true)
		handoff.restoreSynchronouslyIfNeeded()
		#expect(wifi.poweredOn == true)
		#expect(wifi.setPowerCalls == [false, true])
	}

	@Test func synchronousRestoreSkipsWhenWeDidNotDisable() {
		let (handoff, wifi) = makeHandoff()
		handoff.restoreSynchronouslyIfNeeded()
		#expect(wifi.setPowerCalls.isEmpty)
	}
}
