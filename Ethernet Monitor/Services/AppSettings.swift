//
//  AppSettings.swift
//  Ethernet Monitor
//
//  Injectable UserDefaults access plus a fixed mock for tests.
//

import Foundation

/// The policy surface services read; per-event keys stay an implementation
/// detail of the master-switch gating.
protocol AppSettingsProviding: Sendable {
	var graphInterval: TimeInterval { get }
	var disableWiFiOnEthernet: Bool { get }
	var trackUsageHistory: Bool { get }
	var usageInterval: TimeInterval { get }
	var memoryWarningThresholdMB: Int { get }
	var shouldNotifyConnection: Bool { get }
	var shouldNotifyHalfDuplex: Bool { get }
	var shouldNotifySpeedFallback: Bool { get }
	var pingTarget: String { get }
}

struct AppSettings: AppSettingsProviding {
	private let defaults: UserDefaults

	init(defaults: UserDefaults = .standard) {
		self.defaults = defaults
	}

	var graphInterval: TimeInterval {
		let saved = defaults.double(forKey: AppStorageKeys.graphInterval)
		return saved > 0 ? saved : AppSettingsDefaults.graphInterval
	}

	var disableWiFiOnEthernet: Bool {
		flag(AppStorageKeys.disableWiFiOnEthernet, default: AppSettingsDefaults.disableWiFiOnEthernet)
	}

	// Defaults on to match the Usage pane; @AppStorage doesn't write its
	// default, so an unset key must read as on.
	var trackUsageHistory: Bool {
		flag(AppStorageKeys.trackUsageHistory, default: AppSettingsDefaults.trackUsageHistory)
	}

	var usageInterval: TimeInterval {
		let saved = defaults.double(forKey: AppStorageKeys.usageInterval)
		return saved > 0 ? saved : AppSettingsDefaults.usageInterval
	}

	/// 0 is off; anything outside the picker's values falls back to the default.
	var memoryWarningThresholdMB: Int {
		guard let saved = defaults.object(forKey: AppStorageKeys.memoryWarningThresholdMB) as? Int else {
			return AppSettingsDefaults.memoryWarningThresholdMB
		}
		guard AppSettingsDefaults.memoryWarningThresholds.contains(saved) else {
			return AppSettingsDefaults.memoryWarningThresholdMB
		}
		return saved
	}

	var shouldNotifyConnection: Bool {
		shouldNotify(AppStorageKeys.notifyConnection, default: AppSettingsDefaults.notifyConnection)
	}

	var shouldNotifyHalfDuplex: Bool {
		shouldNotify(AppStorageKeys.notifyHalfDuplex, default: AppSettingsDefaults.notifyHalfDuplex)
	}

	var shouldNotifySpeedFallback: Bool {
		shouldNotify(AppStorageKeys.notifySpeedFallback, default: AppSettingsDefaults.notifySpeedFallback)
	}

	/// Empty means the gateway; validation happens where the target is used.
	var pingTarget: String {
		defaults.string(forKey: AppStorageKeys.pingTarget) ?? AppSettingsDefaults.pingTarget
	}

	/// A per-event toggle only fires while the master switch is on.
	private func shouldNotify(_ key: String, default defaultValue: Bool) -> Bool {
		flag(AppStorageKeys.enableNotifications, default: AppSettingsDefaults.enableNotifications)
			&& flag(key, default: defaultValue)
	}

	// An unset key must read as its declared default; @AppStorage doesn't write one.
	private func flag(_ key: String, default defaultValue: Bool) -> Bool {
		defaults.object(forKey: key) as? Bool ?? defaultValue
	}
}
