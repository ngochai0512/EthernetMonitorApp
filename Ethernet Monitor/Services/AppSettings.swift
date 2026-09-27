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
		defaults.bool(forKey: AppStorageKeys.notifyConnection)
	}

	var notifyHalfDuplex: Bool {
		defaults.bool(forKey: AppStorageKeys.notifyHalfDuplex)
	}

	var notifySpeedFallback: Bool {
		defaults.bool(forKey: AppStorageKeys.notifySpeedFallback)
	}

	var graphInterval: TimeInterval {
		let saved = defaults.double(forKey: AppStorageKeys.graphInterval)
		return saved > 0 ? saved : 0.5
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

	var shouldNotifyConnection: Bool { enableNotifications && notifyConnection }
	var shouldNotifyHalfDuplex: Bool { enableNotifications && notifyHalfDuplex }
	var shouldNotifySpeedFallback: Bool { enableNotifications && notifySpeedFallback }
}
