//
//  HandoffOwnershipStore.swift
//  Ethernet Monitor
//
//  Remembers, across launches, whether the hand-off turned Wi-Fi off.
//

import Foundation

/// Whether the hand-off is the one holding the Wi-Fi radio off.
///
/// Persisted rather than held in memory: a restart while still docked would
/// otherwise forget that a restore is owed, stranding the radio off with no way
/// back except the menu bar. Only ever set by the hand-off itself, so a Wi-Fi
/// switch the user flipped is never claimed or reversed.
protocol HandoffOwnershipStoring: Sendable {
	func hasDisabledWiFi() -> Bool
	func setHasDisabledWiFi(_ value: Bool)
}

struct UserDefaultsHandoffOwnership: HandoffOwnershipStoring {
	private let defaults: UserDefaults

	init(defaults: UserDefaults = .standard) {
		self.defaults = defaults
	}

	func hasDisabledWiFi() -> Bool {
		defaults.bool(forKey: AppStorageKeys.wifiHandoffDisabledWiFi)
	}

	func setHasDisabledWiFi(_ value: Bool) {
		defaults.set(value, forKey: AppStorageKeys.wifiHandoffDisabledWiFi)
	}
}
