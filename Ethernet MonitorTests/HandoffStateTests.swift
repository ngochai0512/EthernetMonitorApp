//
//  HandoffStateTests.swift
//  Ethernet MonitorTests
//
//  Hand-off policy and failure messaging.
//

import Foundation
import Testing
@testable import Ethernet_Monitor

@Suite("Hand-off state")
@MainActor
struct HandoffStateTests {
	private func freshDefaults() -> UserDefaults {
		UserDefaults(suiteName: "test.\(UUID().uuidString)")!
	}

	private func makeState(
		disableWiFi: Bool,
		wifi: MockWiFiController = MockWiFiController()
	) -> (HandoffState, MockWiFiController, UserDefaults) {
		let defaults = freshDefaults()
		defaults.set(disableWiFi, forKey: AppStorageKeys.disableWiFiOnEthernet)
		let settings = AppSettings(defaults: defaults)
		let handoff = EthernetWiFiHandoff(
			wifi: wifi,
			settings: settings,
			ownership: MockHandoffOwnership()
		)
		let state = HandoffState(handoff: handoff, settings: settings)
		return (state, wifi, defaults)
	}

	@Test func disableAppliesToTheCurrentLink() async {
		let (state, wifi, _) = makeState(disableWiFi: true)
		await state.settingChanged(isConnected: true, isEthernet: true)
		#expect(wifi.poweredOn == false)
	}

	@Test func settingDisabledRestoresWiFi() async {
		let (state, wifi, defaults) = makeState(disableWiFi: true)
		await state.settingChanged(isConnected: true, isEthernet: true)
		#expect(wifi.poweredOn == false)

		defaults.set(false, forKey: AppStorageKeys.disableWiFiOnEthernet)
		await state.settingChanged(isConnected: true, isEthernet: true)
		#expect(wifi.poweredOn == true)
	}

	@Test func linkChangeAppliesOnlyForEthernet() async {
		let (state, wifi, _) = makeState(disableWiFi: true)
		await state.linkDidChange(isConnected: true, isEthernet: false)
		#expect(wifi.setPowerCalls.isEmpty)

		await state.linkDidChange(isConnected: true, isEthernet: true)
		#expect(wifi.poweredOn == false)
	}

	@Test func failureSurfacesAMessage() async {
		let wifi = MockWiFiController()
		wifi.refuseChanges()
		let (state, _, _) = makeState(disableWiFi: true, wifi: wifi)
		await state.settingChanged(isConnected: true, isEthernet: true)
		#expect(state.message != nil)
	}

	@Test func terminationRestoresWiFi() async {
		let (state, wifi, _) = makeState(disableWiFi: true)
		await state.settingChanged(isConnected: true, isEthernet: true)
		#expect(wifi.poweredOn == false)

		state.prepareForTermination()
		#expect(wifi.poweredOn == true)
	}
}
