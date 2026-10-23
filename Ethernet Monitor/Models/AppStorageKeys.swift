//
//  AppStorageKeys.swift
//  Ethernet Monitor
//
//  Single source of truth for all UserDefaults keys.
//
//  Created by Ngọc Hải on 5/9/26.
//

import Foundation

enum AppStorageKeys {
	// Menu bar / appearance — values are stored; never rename them.
	static let rateStyle = "rateStyle"
	static let menuBarMode = "menuBarMode"
	static let menuStyle = "menuStyle"
	static let networkIcon = "networkIcon"
	static let showRateGraph = "showRateGraph"
	static let graphInterval = "graphInterval"
	static let linkSpeedStyle = "linkSpeedStyle"
	static let bandwidthUnit = "bandwidthUnit"

	// Usage recap — values are stored; never rename them.
	static let trackUsageHistory = "trackUsageHistory"
	static let usageInterval = "usageInterval"
	static let usagePeriod = "usagePeriod"

	// Notifications
	static let enableNotifications = "enableNotifications"
	static let notifyConnection = "notifyConnection"
	static let notifyHalfDuplex = "notifyHalfDuplex"
	static let notifySpeedFallback = "notifySpeedFallback"

	// Ethernet
	static let disableWiFiOnEthernet = "disableWiFiOnEthernet"
	// True while the hand-off is the one holding the radio off, so a restart
	// still knows a restore is owed. Never rename: it would leak a powered-off radio.
	static let wifiHandoffDisabledWiFi = "wifiHandoffDisabledWiFi"

	// Updates
	static let autoCheckForUpdates = "autoCheckForUpdates"
	static let autoDownloadUpdates = "autoDownloadUpdates"
	static let autoInstallUpdates = "autoInstallUpdates"
	static let beta = "beta"

	// Localization — never rename: it would reset the user's language choice.
	static let appLanguage = "appLanguage"
}
