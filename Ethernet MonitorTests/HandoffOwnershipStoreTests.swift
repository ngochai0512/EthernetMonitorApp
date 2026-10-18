//
//  HandoffOwnershipStoreTests.swift
//  Ethernet MonitorTests
//
//  Persisted hand-off ownership: defaults, round trip, storage key.
//

import Foundation
import Testing
@testable import Ethernet_Monitor

@Suite("Handoff ownership store")
struct HandoffOwnershipStoreTests {
	private func freshDefaults() -> UserDefaults {
		UserDefaults(suiteName: "test.\(UUID().uuidString)")!
	}

	@Test func defaultsToNoOwnership() {
		// Nothing stored yet: we must not claim the radio was ours to switch on.
		#expect(!UserDefaultsHandoffOwnership(defaults: freshDefaults()).hasDisabledWiFi())
	}

	@Test func roundTripsOwnership() {
		let store = UserDefaultsHandoffOwnership(defaults: freshDefaults())
		store.setHasDisabledWiFi(true)
		#expect(store.hasDisabledWiFi())
		store.setHasDisabledWiFi(false)
		#expect(!store.hasDisabledWiFi())
	}

	@Test func writesUnderTheStorageKey() {
		let defaults = freshDefaults()
		UserDefaultsHandoffOwnership(defaults: defaults).setHasDisabledWiFi(true)
		// Guards the key, which must never be renamed: a rename leaks a powered-off radio.
		#expect(defaults.bool(forKey: AppStorageKeys.wifiHandoffDisabledWiFi))
	}
}
