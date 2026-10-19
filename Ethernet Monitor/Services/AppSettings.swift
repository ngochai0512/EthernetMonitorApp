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
}

struct AppSettings: AppSettingsProviding {
	private let defaults: UserDefaults

	init(defaults: UserDefaults = .standard) {
		self.defaults = defaults
	}

	var enableNotifications: Bool {
		defaults.bool(forKey: AppStorageKeys.enableNotifications)
	}

	var notifyConnection: Bool {
		eventFlag(AppStorageKeys.notifyConnection)
	}

	var notifyHalfDuplex: Bool {
		eventFlag(AppStorageKeys.notifyHalfDuplex)
	}

	var notifySpeedFallback: Bool {
		eventFlag(AppStorageKeys.notifySpeedFallback)
	}

	// Per-event flags default on to match GeneralPane's @AppStorage defaults;
	// @AppStorage doesn't write its default, so an unset key must read as on.
	private func eventFlag(_ key: String) -> Bool {
		defaults.object(forKey: key) as? Bool ?? true
	}

	var graphInterval: TimeInterval {
		let saved = defaults.double(forKey: AppStorageKeys.graphInterval)
		return saved > 0 ? saved : 0.5
	}

	var disableWiFiOnEthernet: Bool {
		defaults.bool(forKey: AppStorageKeys.disableWiFiOnEthernet)
	}

	// Defaults on to match the Usage pane; @AppStorage doesn't write its
	// default, so an unset key must read as on.
	var trackUsageHistory: Bool {
		defaults.object(forKey: AppStorageKeys.trackUsageHistory) as? Bool ?? true
	}

	var usageInterval: TimeInterval {
		let saved = defaults.double(forKey: AppStorageKeys.usageInterval)
		return saved > 0 ? saved : UsageRecorder.defaultInterval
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

// Fixed values for tests.
struct MockAppSettings: AppSettingsProviding {
	var enableNotifications = false
	var notifyConnection = false
	var notifyHalfDuplex = false
	var notifySpeedFallback = false
	var graphInterval: TimeInterval = 0.5
	var disableWiFiOnEthernet = false
	var trackUsageHistory = false
	var usageInterval: TimeInterval = 60

	var shouldNotifyConnection: Bool { enableNotifications && notifyConnection }
	var shouldNotifyHalfDuplex: Bool { enableNotifications && notifyHalfDuplex }
	var shouldNotifySpeedFallback: Bool { enableNotifications && notifySpeedFallback }
}
