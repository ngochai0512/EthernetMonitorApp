//
//  AppSettingsTests.swift
//  Ethernet MonitorTests
//
//  Defaults gating, fallbacks, and the mock.
//

import Foundation
import Testing
@testable import Ethernet_Monitor

@Suite("AppSettings")
struct AppSettingsTests {
	private func freshDefaults() -> UserDefaults {
		UserDefaults(suiteName: "test.\(UUID().uuidString)")!
	}

	@Test func defaultsToSafeValues() {
		let s = AppSettings(defaults: freshDefaults())
		#expect(s.graphInterval == 1.0)
		#expect(!s.shouldNotifyConnection)
		#expect(AppSettingsDefaults.graphSampleCount == 120)
		#expect(s.memoryWarningThresholdMB == 150)
	}

	@Test func memoryWarningAcceptsOnlyKnownThresholds() {
		let d = freshDefaults()

		d.set(0, forKey: AppStorageKeys.memoryWarningThresholdMB)
		#expect(AppSettings(defaults: d).memoryWarningThresholdMB == 0)

		d.set(300, forKey: AppStorageKeys.memoryWarningThresholdMB)
		#expect(AppSettings(defaults: d).memoryWarningThresholdMB == 300)

		// A hand-edited or newer value must not silently disable the prompt.
		d.set(200, forKey: AppStorageKeys.memoryWarningThresholdMB)
		#expect(AppSettings(defaults: d).memoryWarningThresholdMB == 150)
	}

	// Unset per-event keys must match the General pane's displayed defaults.
	@Test func unsetEventFlagsDefaultOn() {
		#expect(AppSettingsDefaults.notifyConnection)
		#expect(AppSettingsDefaults.notifyHalfDuplex)
		#expect(AppSettingsDefaults.notifySpeedFallback)
	}

	@Test func unsetEventFlagsGateOnceMasterEnabled() {
		let d = freshDefaults()
		d.set(true, forKey: AppStorageKeys.enableNotifications)
		let s = AppSettings(defaults: d)
		#expect(s.shouldNotifyConnection)
		#expect(s.shouldNotifyHalfDuplex)
		#expect(s.shouldNotifySpeedFallback)
	}

	@Test func readsStoredFlags() {
		let d = freshDefaults()
		d.set(true, forKey: AppStorageKeys.enableNotifications)
		d.set(true, forKey: AppStorageKeys.notifyConnection)
		d.set(false, forKey: AppStorageKeys.notifyHalfDuplex)
		d.set(true, forKey: AppStorageKeys.notifySpeedFallback)
		let s = AppSettings(defaults: d)
		#expect(s.shouldNotifyConnection)
		#expect(!s.shouldNotifyHalfDuplex)
		#expect(s.shouldNotifySpeedFallback)
	}

	@Test func masterSwitchGatesAllNotifications() {
		let d = freshDefaults()
		d.set(false, forKey: AppStorageKeys.enableNotifications)
		d.set(true, forKey: AppStorageKeys.notifyConnection)
		d.set(true, forKey: AppStorageKeys.notifyHalfDuplex)
		d.set(true, forKey: AppStorageKeys.notifySpeedFallback)
		let s = AppSettings(defaults: d)
		#expect(!s.shouldNotifyConnection)
		#expect(!s.shouldNotifyHalfDuplex)
		#expect(!s.shouldNotifySpeedFallback)
	}

	@Test func graphIntervalPassthrough() {
		let d = freshDefaults()
		d.set(1.0, forKey: AppStorageKeys.graphInterval)
		#expect(AppSettings(defaults: d).graphInterval == 1.0)
	}

	@Test func zeroOrMissingGraphIntervalFallsBack() {
		let d = freshDefaults()
		d.set(0.0, forKey: AppStorageKeys.graphInterval)
		#expect(AppSettings(defaults: d).graphInterval == 1.0)
		#expect(AppSettings(defaults: freshDefaults()).graphInterval == 1.0)
	}

	// MARK: - Usage recap

	@Test func usageTrackingDefaultsOn() {
		#expect(AppSettings(defaults: freshDefaults()).trackUsageHistory)
	}

	@Test func readsStoredUsageTracking() {
		let d = freshDefaults()
		d.set(false, forKey: AppStorageKeys.trackUsageHistory)
		#expect(!AppSettings(defaults: d).trackUsageHistory)
	}

	@Test func usageIntervalDefaultsToOneMinute() {
		#expect(AppSettings(defaults: freshDefaults()).usageInterval == 60)
	}

	@Test func zeroOrMissingUsageIntervalFallsBack() {
		let d = freshDefaults()
		d.set(0.0, forKey: AppStorageKeys.usageInterval)
		#expect(AppSettings(defaults: d).usageInterval == 60)
	}

	@Test func mockUsageTrackingDefaultsOff() {
		#expect(!MockAppSettings().trackUsageHistory)
		#expect(MockAppSettings(trackUsageHistory: true).trackUsageHistory)
		#expect(MockAppSettings().usageInterval == 60)
	}

	// MARK: - Ping target

	@Test func pingTargetDefaultsToEmpty() {
		#expect(AppSettings(defaults: freshDefaults()).pingTarget.isEmpty)
	}

	@Test func readsStoredPingTarget() {
		let d = freshDefaults()
		d.set("1.1.1.1", forKey: AppStorageKeys.pingTarget)
		#expect(AppSettings(defaults: d).pingTarget == "1.1.1.1")
	}

	// MARK: - Wi-Fi hand-off

	@Test func disableWiFiOnEthernetDefaultsOff() {		#expect(!AppSettings(defaults: freshDefaults()).disableWiFiOnEthernet)
	}

	@Test func readsStoredDisableWiFiOnEthernet() {
		let d = freshDefaults()
		d.set(true, forKey: AppStorageKeys.disableWiFiOnEthernet)
		#expect(AppSettings(defaults: d).disableWiFiOnEthernet)
	}

	@Test func mockDisableWiFiOnEthernet() {
		#expect(!MockAppSettings().disableWiFiOnEthernet)
		#expect(MockAppSettings(disableWiFiOnEthernet: true).disableWiFiOnEthernet)
	}

	@Test func mockDefaults() {
		let m = MockAppSettings(
			shouldNotifyConnection: true,
			shouldNotifyHalfDuplex: false,
			shouldNotifySpeedFallback: true,
			graphInterval: 2.0
		)
		#expect(m.shouldNotifyConnection)
		#expect(!m.shouldNotifyHalfDuplex)
		#expect(m.graphInterval == 2.0)
	}
}
