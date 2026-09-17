//
//  AppStorageKeys.swift
//  Ethernet Monitor
//
//  Created by Ngọc Hải on 5/9/26.
//

import Foundation

enum AppStorageKeys {
	// Menu bar / appearance (stored strings preserved — do not rename values)
	static let rateStyle = "rateStyle"
	static let menuBarMode = "menuBarMode"
	static let menuStyle = "menuStyle"
	static let networkIcon = "networkIcon"
	static let showRateGraph = "showRateGraph"
	static let graphInterval = "graphInterval"

	// Notifications
	static let enableNotifications = "enableNotifications"
	static let notifyConnection = "notifyConnection"
	static let notifyHalfDuplex = "notifyHalfDuplex"
	static let notifySpeedFallback = "notifySpeedFallback"

	// Updates
	static let autoCheckForUpdates = "autoCheckForUpdates"
	static let autoDownloadUpdates = "autoDownloadUpdates"
	static let autoInstallUpdates = "autoInstallUpdates"
	static let beta = "beta"
}
