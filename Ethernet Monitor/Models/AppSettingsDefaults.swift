//
//  AppSettingsDefaults.swift
//  Ethernet Monitor
//
//  One default per persisted key, shared by views and services.
//

import Foundation

/// Defaults live beside the keys, so `@AppStorage` and `AppSettings` can't drift.
nonisolated enum AppSettingsDefaults {
	// Timing
	static let graphInterval: TimeInterval = 1.0
	static let usageInterval: TimeInterval = 60

	// Graph detail: how many points the sparkline draws.
	static let graphSampleCount = 120

	// Toggles whose unset value is on
	static let trackUsageHistory = true
	static let notifyConnection = true
	static let notifyHalfDuplex = true
	static let notifySpeedFallback = true

	// Toggles whose unset value is off
	static let enableNotifications = false
	static let disableWiFiOnEthernet = false
	static let beta = false

	// Appearance
	static let showRateGraph = true
	static let menuBarMode = MenuBarMode.icon
	static let networkIcon = NetworkIcon.server
	static let menuStyle = MenuBarStyle.bento
	static let rateStyle = RateStyle.compact
	static let linkSpeedStyle = LinkSpeedStyle.compact
	static let bandwidthUnit = BandwidthUnit.bits

	// Usage
	static let usagePeriod = UsagePeriod.month

	// Ping: empty means "ping the default gateway".
	static let pingTarget = ""

	// Memory guard: 0 is off; any other value must be one of the thresholds.
	static let memoryWarningThresholdMB = 150
	static let memoryWarningThresholds = [0, 150, 300]
}
