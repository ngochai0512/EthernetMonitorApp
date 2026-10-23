//
//  Strings.swift
//  Ethernet Monitor
//
//  Single source of truth for user-facing copy, so translations live in one
//  place instead of scattered through views and services.
//

import Foundation
import Observation

/// Language choices offered in Settings.
nonisolated enum AppLanguage: String, CaseIterable, Identifiable {
	case system
	case english = "en"
	case vietnamese = "vi"

	var id: String {
		rawValue
	}

	/// Language copy should render in; unknown system languages fall back to English.
	static func resolved(preferred: String?) -> AppLanguage {
		guard let preferred, preferred.hasPrefix("vi") else {
			return .english
		}
		return .vietnamese
	}
}

/// Selected language, persisted across launches, with its resource bundle cached.
@MainActor
@Observable
final class LanguageStore {
	static let shared = LanguageStore()

	private let defaults: UserDefaults
	private var cachedBundle: (language: AppLanguage, bundle: Bundle)?

	private(set) var selection: AppLanguage

	init(defaults: UserDefaults = .standard) {
		self.defaults = defaults
		let raw = defaults.string(forKey: AppStorageKeys.appLanguage)
		self.selection = AppLanguage(rawValue: raw ?? "") ?? .system
	}

	/// The language copy actually renders in; `.system` never reaches this.
	var resolved: AppLanguage {
		selection == .system
			? AppLanguage.resolved(preferred: Locale.preferredLanguages.first)
			: selection
	}

	var bundle: Bundle {
		let language = resolved
		if let cachedBundle, cachedBundle.language == language {
			return cachedBundle.bundle
		}
		let bundle = Self.bundle(for: language)
		cachedBundle = (language, bundle)
		return bundle
	}

	func select(_ language: AppLanguage) {
		guard language != selection else {
			return
		}
		selection = language
		defaults.set(language.rawValue, forKey: AppStorageKeys.appLanguage)
		cachedBundle = nil
	}

	/// English is the development language, so it needs its own `.lproj` too;
	/// the main bundle would otherwise follow the Mac's language.
	private static func bundle(for language: AppLanguage) -> Bundle {
		guard
			let path = Bundle.main.path(forResource: language.rawValue, ofType: "lproj"),
			let bundle = Bundle(path: path)
		else {
			return .main
		}
		return bundle
	}
}

/// Every user-facing string the views and services render.
///
/// Each value is looked up in `Localizable.xcstrings` through the bundle for the
/// selected `AppLanguage`; the English text is both the key and the fallback, so
/// a missing translation still reads correctly. Keep keys stable: changing one
/// drops its translation. Measurement formatting (for example "12.4 Mbps") stays
/// with `BandwidthFormatting.swift`, because digits and unit symbols are shared
/// across languages. Model display copy stays on the model types, which remain
/// free of presentation dependencies.
@MainActor
enum Strings {
	/// Stand-in when a value is missing; never translated.
	static let placeholder = "—"

	/// Resolves a key against the selected language, returning the key itself
	/// when the translation is missing.
	private static func localized(_ key: String, comment: String = "") -> String {
		NSLocalizedString(
			key,
			tableName: nil,
			bundle: LanguageStore.shared.bundle,
			value: key,
			comment: comment)
	}

	// MARK: - App

	static var appName: String { localized("Ethernet Monitor", comment: "Product name; keep untranslated") }
	static var aboutWindow: String { localized("About Ethernet Monitor", comment: "About window and app-menu item") }
	static var quitApp: String { localized("Quit Ethernet Monitor", comment: "App-menu item") }

	// MARK: - Menu bar and popover header

	static var settings: String { localized("Settings", comment: "Settings button tooltip") }
	static var about: String { localized("About", comment: "About button tooltip and Settings category") }
	static var quit: String { localized("Quit", comment: "Quit button tooltip") }
	static var openSettings: String { localized("Open Settings", comment: "Accessibility label for the Settings button") }
	static var openAbout: String { localized("Open About", comment: "Accessibility label for the About button") }
	static var linkDegraded: String { localized("Link degraded", comment: "Accessibility label for the degraded-link warning icon") }

	static var cardStatus: String { localized("Status", comment: "Menu row label for the connection state") }
	static var cardType: String { localized("Type", comment: "Menu row label for the active connection type") }
	static var cardLiveRate: String { localized("Live Rate", comment: "Menu card title for the throughput graph") }
	static var cardDownload: String { localized("Download", comment: "Menu row label for incoming traffic") }
	static var cardUpload: String { localized("Upload", comment: "Menu row label for outgoing traffic") }
	static var cardInterface: String { localized("Interface", comment: "Menu row label for the network interface name") }
	static var cardAdapter: String { localized("Adapter", comment: "Menu row label for the Ethernet adapter") }
	static var cardIPv4: String { localized("IPv4", comment: "Menu card title for the IPv4 address") }
	static var cardIPv6: String { localized("IPv6", comment: "Menu card title for the IPv6 address") }
	static var cardGateway: String { localized("Gateway", comment: "Menu row label for the default gateway") }
	static var cardDuplexMode: String { localized("Duplex Mode", comment: "Menu row label for the link duplex") }
	static var cardLinkSpeed: String { localized("Link Speed", comment: "Menu card title for the negotiated speed") }

	static var fieldIPv4Address: String { localized("IPv4 Address", comment: "List row label for the IPv4 address") }
	static var fieldIPv6Address: String { localized("IPv6 Address", comment: "List row label for the IPv6 address") }
	static var fieldNegotiatingSpeed: String { localized("Negotiating Speed", comment: "List row label for the negotiated link speed") }

	static var disconnectedTitle: String { localized("No Ethernet connection.") }
	static var disconnectedMessage: String { localized("Connect an Ethernet cable to see live stats.") }

	// MARK: - Values

	static var connected: String { localized("Connected", comment: "Link status") }
	static var disconnected: String { localized("Disconnected", comment: "Link status and connection type") }

	// MARK: - Settings shell

	static var paneGeneral: String { localized("General", comment: "Settings category and window title") }
	static var paneAppearance: String { localized("Appearance", comment: "Settings category and window title") }
	static var paneUsage: String { localized("Usage", comment: "Settings category and window title") }
	static var paneUpdates: String { localized("Updates", comment: "Settings category and window title") }
	static var selectCategory: String { localized("Select a category", comment: "Empty settings detail") }

	// MARK: - General settings

	static var sectionSystem: String { localized("System", comment: "Settings section") }
	static var startAtLogin: String { localized("Start at login") }
	static var language: String { localized("Language", comment: "Language picker label") }
	static var languageSystem: String { localized("System", comment: "Language follows the macOS setting") }
	static var loginEnableFailed: String { localized("Couldn't turn on Start at login. Check System Settings → General → Login Items.") }
	static var loginDisableFailed: String { localized("Couldn't turn off Start at login. Check System Settings → General → Login Items.") }
	static var sectionEthernet: String { localized("Ethernet", comment: "Settings section") }
	static var turnOffWiFi: String { localized("Turn off Wi-Fi when Ethernet is connected") }
	static var turnOffWiFiDescription: String { localized("Frees the Wi-Fi radio while wired. AirDrop, AirPlay, Handoff, and Wi-Fi VPNs stop working while it's off.") }
	static var sectionNotifications: String { localized("Notifications", comment: "Settings section") }
	static var enableNotifications: String { localized("Enable notifications") }
	static var enableNotificationsDescription: String { localized("Alert when losing connection, half-duplex, or link speed fallback. They will not be used for any advertising purposes.") }
	static var notifyConnection: String { localized("Connect / disconnect") }
	static var notifyHalfDuplex: String { localized("Half-duplex detected") }
	static var notifySpeedFallback: String { localized("Link speed fallback") }
	static var notificationsDenied: String { localized("Denied in System Settings → Notifications.") }
	static var notificationPermissionFailed: String { localized("Couldn't request notification permission. Check System Settings → Notifications.") }

	// MARK: - Appearance settings

	static var sectionMenuBar: String { localized("Menu Bar", comment: "Settings section") }
	static var mode: String { localized("Mode", comment: "Menu-bar label mode picker") }
	static var rateFormat: String { localized("Rate format") }
	static var units: String { localized("Units", comment: "Throughput unit picker") }
	static var linkSpeedFormat: String { localized("Link speed format") }
	static var preview: String { localized("Preview", comment: "Menu-bar label preview") }
	static var sectionStatusSymbols: String { localized("Status Symbols", comment: "Settings section") }
	static var iconPreview: String { localized("Icon Preview") }
	static var sectionMenuLayout: String { localized("Menu Layout", comment: "Settings section") }
	static var style: String { localized("Style", comment: "Menu layout picker") }
	static var sectionGraph: String { localized("Graph", comment: "Settings section") }
	static var showLiveGraph: String { localized("Show live graph") }
	static var updateSpeed: String { localized("Update speed") }
	static var updateSpeedUltraFast: String { localized("Ultra-fast (0.25s)") }
	static var updateSpeedFast: String { localized("Fast (0.5s)") }
	static var updateSpeedNormal: String { localized("Normal (1s)") }
	static var updateSpeedPowerSaver: String { localized("Power saver (2s)") }
	static var graphFootnote: String { localized("Faster updates feel smoother but wake CPU more often. Affects live graph and menu bar metrics.") }

	// MARK: - Usage settings

	static var collectingData: String { localized("Collecting data") }
	static var collectingDataDescription: String { localized("Totals, peaks, and graphs appear after the first samples. Only traffic while Ethernet Monitor is running is counted.") }
	static var trackingOff: String { localized("Tracking is off") }
	static var trackingOffDescription: String { localized("Turn on Track usage history below to start collecting totals and peaks.") }
	static var sectionTracking: String { localized("Tracking", comment: "Settings section") }
	static var clearUsageHistoryQuestion: String { localized("Clear usage history?") }
	static var clearHistory: String { localized("Clear history") }
	static var cancel: String { localized("Cancel") }
	static var clearHistoryMessage: String { localized("This deletes every recorded total and peak. It can't be undone.") }
	static var period: String { localized("Period", comment: "Usage window picker") }
	static var mostActiveDay: String { localized("MOST ACTIVE DAY") }
	static var peakHour: String { localized("PEAK HOUR") }
	static var totalData: String { localized("TOTAL DATA") }
	static var yourDataUsage: String { localized("YOUR DATA USAGE") }
	static var dataUsageByDay: String { localized("Data usage by day", comment: "Accessibility label for the usage chart") }
	static var trackUsageHistory: String { localized("Track usage history") }
	static var trackUsageHistoryDescription: String { localized("Records totals and peak rates in the background. Data stays on this Mac.") }
	static var sampleEvery: String { localized("Sample every") }
	static var sampleThirtySeconds: String { localized("30 seconds") }
	static var sampleOneMinute: String { localized("1 minute") }
	static var sampleTwoMinutes: String { localized("2 minutes") }
	static var samplingFootnote: String { localized("Only traffic while Ethernet Monitor is running is counted. Faster sampling catches shorter peaks but wakes the CPU more often.") }
	static var clearUsageHistory: String { localized("Clear usage history") }
	static var chartDownloaded: String { localized("Downloaded", comment: "Usage chart metric") }
	static var chartUploaded: String { localized("Uploaded", comment: "Usage chart metric") }
	static var chartAxisDay: String { localized("Day", comment: "Usage chart axis") }
	static var chartAxisVolume: String { localized("Volume", comment: "Usage chart axis") }
	static var chartAxisTime: String { localized("Time", comment: "Live rate chart axis") }
	static var chartAxisRate: String { localized("Rate", comment: "Live rate chart axis") }
	static var sampling: String { localized("Sampling…", comment: "Shown until the rate graph has two samples") }

	// MARK: - Update settings

	static var sectionAutomaticUpdates: String { localized("Automatic Updates", comment: "Settings section") }
	static var autoCheckForUpdates: String { localized("Automatically check for updates in the background") }
	static var autoDownloadUpdates: String { localized("Automatically download updates") }
	static var autoInstallUpdates: String { localized("Automatically install updates") }
	static var autoInstallDescription: String { localized("Download requires check; install requires download.") }
	static var sectionVersion: String { localized("Version", comment: "Settings section") }
	static var currentVersion: String { localized("Current version") }
	static var upToDate: String { localized("Up-to-date") }
	static var checkForUpdates: String { localized("Check for updates") }
	static var checkNow: String { localized("Check now") }
	static var sectionAdvanced: String { localized("Advanced", comment: "Settings section") }
	static var betaUpdates: String { localized("Beta updates") }
	static var betaConfirmTitle: String { localized("Turn on beta updates?") }
	static var turnOn: String { localized("Turn On") }
	static var betaConfirmMessage: String { localized("You can experience every latest features before other users. However, it is unstable and may contain bugs. Use with caution.") }

	// MARK: - About

	static var aboutTagline: String { localized("Live Ethernet status, rates\nand link health for your Mac.") }
	static var copyright: String { localized("© 2026 Ngoc Hari") }
	static var credit: String { localized("Developed by a Hanoian student.") }

	// MARK: - Notifications

	static var halfDuplexNotificationBody: String { localized("The Ethernet link fell back to half-duplex. Double-check your converter or Ethernet cable.") }
	static var speedDowngradedNotificationTitle: String { localized("Link speed downgraded") }

	// MARK: - Wi-Fi handoff errors

	static var wifiDisableFailed: String { localized("Couldn't turn Wi-Fi off. Check that Ethernet Monitor can control Wi-Fi.") }
	static var wifiRestoreFailed: String { localized("Couldn't turn Wi-Fi back on. Switch it on from the menu bar.") }

	// MARK: - Composed strings

	static func aboutVersion(_ version: String, build: String) -> String {
		String(format: localized("Version %@ (%@)"), version, build)
	}

	static func lastChecked(_ date: String) -> String {
		String(format: localized("Last checked: %@"), date)
	}

	static func menuBarRates(download: String, upload: String) -> String {
		String(format: localized("Download %@, upload %@"), download, upload)
	}

	static func menuBarLinkSpeed(_ speed: String) -> String {
		String(format: localized("Link speed %@"), speed)
	}

	static func dataUsageSummary(downloaded: String, uploaded: String) -> String {
		String(format: localized("Downloaded %@, uploaded %@."), downloaded, uploaded)
	}

	static func peakDownload(rate: String, date: String) -> String {
		String(format: localized("Peak download %@ · %@"), rate, date)
	}

	static func peakUpload(rate: String, date: String) -> String {
		String(format: localized("Peak upload %@ · %@"), rate, date)
	}

	static func speedDowngradedNotificationBody(interface: String, from previous: String, to current: String) -> String {
		String(format: localized("%@: %@ → %@"), interface, previous, current)
	}

	static func connectedNotificationBody(type: String, interface: String) -> String {
		String(format: localized("Now connected via %@ (%@)."), type, interface)
	}

	static func disconnectedNotificationBody(interface: String) -> String {
		String(format: localized("%@ went offline."), interface)
	}

	static func rateAccessibilityLabel(_ direction: String) -> String {
		String(format: localized("%@ rate"), direction)
	}
}
