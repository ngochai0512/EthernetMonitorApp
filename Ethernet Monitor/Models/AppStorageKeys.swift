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

	// Notifications
	static let enableNotifications = "enableNotifications"
	static let notifyConnection = "notifyConnection"
	static let notifyHalfDuplex = "notifyHalfDuplex"
	static let notifySpeedFallback = "notifySpeedFallback"

	// Ethernet
	static let disableWiFiOnEthernet = "disableWiFiOnEthernet"

	// Updates
	static let autoCheckForUpdates = "autoCheckForUpdates"
	static let autoDownloadUpdates = "autoDownloadUpdates"
	static let autoInstallUpdates = "autoInstallUpdates"
	static let beta = "beta"
}
