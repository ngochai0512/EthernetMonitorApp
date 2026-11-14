//
//  AppSettings.swift
//  Ethernet Monitor
//
//  Injectable UserDefaults access plus a fixed mock for tests.

import Foundation

/// Thin wrapper around UserDefaults for injectability and testability.
protocol AppSettingsProviding: Sendable {
	var enableNotifications: Bool { get }
	var notifyConnection: Bool { get }
	var notifyHalfDuplex: Bool { get }
	var notifySpeedFallback: Bool { get }
	var shouldNotifyConnection: Bool { get }
	var shouldNotifyHalfDuplex: Bool { get }
	var shouldNotifySpeedFallback: Bool { get }
	var graphInterval: TimeInterval { get }
	var disableWiFiOnEthernet: Bool { get }
	var trackUsageHistory: Bool { get }
	var usageInterval: TimeInterval { get }
	var memoryWarningThresholdMB: Int { get }
}

struct AppSettings: AppSettingsProviding {
	private let defaults: UserDefaults

	init(defaults: UserDefaults = .standard) {
		self.defaults = defaults
	}

	var enableNotifications: Bool {
		flag(AppStorageKeys.enableNotifications, default: AppSettingsDefaults.enableNotifications)
	}

	var notifyConnection: Bool {
		flag(AppStorageKeys.notifyConnection, default: AppSettingsDefaults.notifyConnection)
	}

	var notifyHalfDuplex: Bool {
		flag(AppStorageKeys.notifyHalfDuplex, default: AppSettingsDefaults.notifyHalfDuplex)
	}

	var notifySpeedFallback: Bool {
		flag(AppStorageKeys.notifySpeedFallback, default: AppSettingsDefaults.notifySpeedFallback)
	}

	// An unset key must read as its declared default; @AppStorage doesn't write one.
	private func flag(_ key: String, default defaultValue: Bool) -> Bool {
		defaults.object(forKey: key) as? Bool ?? defaultValue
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
		enableNotifications && notifyConnection
	}
	
	var shouldNotifyHalfDuplex: Bool {
		enableNotifications && notifyHalfDuplex
	}
	
	var shouldNotifySpeedFallback: Bool {
		enableNotifications && notifySpeedFallback
	}
}
