//
//  SettingsPolicyBridgeTests.swift
//  Ethernet MonitorTests
//
//  Policy diffs produced by defaults writes.
//

import Foundation
import Testing
@testable import Ethernet_Monitor

@Suite("SettingsPolicyBridge")
struct SettingsPolicyBridgeTests {
	private func freshDefaults() -> UserDefaults {
		UserDefaults(suiteName: "test.\(UUID().uuidString)")!
	}

	@MainActor
	private func makeBridge(
		defaults: UserDefaults,
		onChange: @escaping (SettingsPolicyChange) -> Void
	) -> SettingsPolicyBridge {
		SettingsPolicyBridge(settings: AppSettings(defaults: defaults), onChange: onChange)
	}

	@Test @MainActor func unrelatedWriteIsIgnored() {
		let defaults = freshDefaults()
		var changes: [SettingsPolicyChange] = []
		let bridge = makeBridge(defaults: defaults) {
			changes.append($0)
		}

		defaults.set(MenuBarStyle.list.rawValue, forKey: AppStorageKeys.menuStyle)
		bridge.defaultsDidChange()

		#expect(changes.isEmpty)
	}

	@Test @MainActor func graphIntervalAsksForSampling() {
		let defaults = freshDefaults()
		var changes: [SettingsPolicyChange] = []
		let bridge = makeBridge(defaults: defaults) {
			changes.append($0)
		}

		defaults.set(1.0, forKey: AppStorageKeys.graphInterval)
		bridge.defaultsDidChange()

		#expect(changes == [.sampling])
	}

	@Test @MainActor func usageToggleAsksForUsage() {
		let defaults = freshDefaults()
		var changes: [SettingsPolicyChange] = []
		let bridge = makeBridge(defaults: defaults) {
			changes.append($0)
		}

		defaults.set(false, forKey: AppStorageKeys.trackUsageHistory)
		bridge.defaultsDidChange()

		#expect(changes == [.usage])
	}

	@Test @MainActor func usageIntervalAsksForUsage() {
		let defaults = freshDefaults()
		var changes: [SettingsPolicyChange] = []
		let bridge = makeBridge(defaults: defaults) {
			changes.append($0)
		}

		defaults.set(120.0, forKey: AppStorageKeys.usageInterval)
		bridge.defaultsDidChange()

		#expect(changes == [.usage])
	}

	@Test @MainActor func handoffToggleAsksForHandoff() {
		let defaults = freshDefaults()
		var changes: [SettingsPolicyChange] = []
		let bridge = makeBridge(defaults: defaults) {
			changes.append($0)
		}

		defaults.set(true, forKey: AppStorageKeys.disableWiFiOnEthernet)
		bridge.defaultsDidChange()

		#expect(changes == [.wifiHandoff])
	}

	@Test @MainActor func combinedWriteReportsEachPolicyOnce() {
		let defaults = freshDefaults()
		var changes: [SettingsPolicyChange] = []
		let bridge = makeBridge(defaults: defaults) {
			changes.append($0)
		}

		defaults.set(1.0, forKey: AppStorageKeys.graphInterval)
		defaults.set(true, forKey: AppStorageKeys.disableWiFiOnEthernet)
		bridge.defaultsDidChange()

		#expect(changes.count == 1)
		#expect(changes[0].contains(.sampling))
		#expect(changes[0].contains(.wifiHandoff))
		#expect(!changes[0].contains(.usage))
	}

	@Test @MainActor func unchangedReadsDoNotRepeatTheChange() {
		let defaults = freshDefaults()
		var changes: [SettingsPolicyChange] = []
		let bridge = makeBridge(defaults: defaults) {
			changes.append($0)
		}

		defaults.set(1.0, forKey: AppStorageKeys.graphInterval)
		bridge.defaultsDidChange()
		bridge.defaultsDidChange()

		#expect(changes == [.sampling])
	}
}
