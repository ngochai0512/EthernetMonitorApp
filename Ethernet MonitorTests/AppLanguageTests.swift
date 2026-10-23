//
//  AppLanguageTests.swift
//  Ethernet MonitorTests
//
//  Language resolution and persisted language choice.
//

import Foundation
import Testing
@testable import Ethernet_Monitor

@Suite("App language")
struct AppLanguageTests {
	@Test func vietnameseSystemLanguageMatches() {
		#expect(AppLanguage.resolved(preferred: "vi") == .vietnamese)
		#expect(AppLanguage.resolved(preferred: "vi-VN") == .vietnamese)
	}

	@Test func englishSystemLanguageMatches() {
		#expect(AppLanguage.resolved(preferred: "en") == .english)
		#expect(AppLanguage.resolved(preferred: "en-GB") == .english)
	}

	@Test func unsupportedSystemLanguageFallsBackToEnglish() {
		#expect(AppLanguage.resolved(preferred: "fr-FR") == .english)
		#expect(AppLanguage.resolved(preferred: nil) == .english)
	}
}

@Suite("Localization catalog")
struct LocalizationCatalogTests {
	@Test func vietnameseBundleCarriesTranslation() throws {
		let path = try #require(Bundle.main.path(forResource: "vi", ofType: "lproj"))
		let bundle = try #require(Bundle(path: path))

		#expect(bundle.localizedString(forKey: "Settings", value: nil, table: nil) == "Cài đặt")
	}
}

@Suite("Language store")
@MainActor
struct LanguageStoreTests {
	private func makeDefaults() throws -> UserDefaults {
		let suite = "LanguageStoreTests"
		let defaults = try #require(UserDefaults(suiteName: suite))
		defaults.removePersistentDomain(forName: suite)
		return defaults
	}

	@Test func defaultsToSystem() throws {
		let defaults = try makeDefaults()
		let store = LanguageStore(defaults: defaults)

		#expect(store.selection == .system)
	}

	@Test func selectionPersistsAcrossStores() throws {
		let defaults = try makeDefaults()
		let store = LanguageStore(defaults: defaults)

		store.select(.vietnamese)

		#expect(store.selection == .vietnamese)
		#expect(AppLanguage(rawValue: defaults.string(forKey: AppStorageKeys.appLanguage) ?? "") == .vietnamese)
		#expect(LanguageStore(defaults: defaults).selection == .vietnamese)
	}
}
