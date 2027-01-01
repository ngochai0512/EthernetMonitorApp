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

	/// Resource bundle for the selected language.
	private static var bundle: Bundle {
		LanguageStore.shared.bundle
	}

	// MARK: - App

	static var appName: String { String(localized: "Ethernet Monitor", bundle: bundle, comment: "Product name; keep untranslated") }
	static var aboutWindow: String { String(localized: "About Ethernet Monitor", bundle: bundle, comment: "About window and app-menu item") }
	static var quitApp: String { String(localized: "Quit Ethernet Monitor", bundle: bundle, comment: "App-menu item") }

	// MARK: - Menu bar and popover header

	static var settings: String { String(localized: "Settings", bundle: bundle, comment: "Settings button tooltip") }
	static var about: String { String(localized: "About", bundle: bundle, comment: "About button tooltip and Settings category") }
	static var quit: String { String(localized: "Quit", bundle: bundle, comment: "Quit button tooltip") }
	static var openSettings: String { String(localized: "Open Settings", bundle: bundle, comment: "Accessibility label for the Settings button") }
	static var openAbout: String { String(localized: "Open About", bundle: bundle, comment: "Accessibility label for the About button") }
	static var linkDegraded: String { String(localized: "Link degraded", bundle: bundle, comment: "Accessibility label for the degraded-link warning icon") }

	static var cardStatus: String { String(localized: "Status", bundle: bundle, comment: "Menu row label for the connection state") }
	static var cardType: String { String(localized: "Type", bundle: bundle, comment: "Menu row label for the active connection type") }
	static var cardLiveRate: String { String(localized: "Live Rate", bundle: bundle, comment: "Menu card title for the throughput graph") }
	static var cardDownload: String { String(localized: "Download", bundle: bundle, comment: "Menu row label for incoming traffic") }
	static var cardUpload: String { String(localized: "Upload", bundle: bundle, comment: "Menu row label for outgoing traffic") }
	static var cardInterface: String { String(localized: "Interface", bundle: bundle, comment: "Menu row label for the network interface name") }
	static var cardAdapter: String { String(localized: "Adapter", bundle: bundle, comment: "Menu row label for the Ethernet adapter") }
	static var cardIPv4: String { String(localized: "IPv4", bundle: bundle, comment: "Menu card title for the IPv4 address") }
	static var cardIPv6: String { String(localized: "IPv6", bundle: bundle, comment: "Menu card title for the IPv6 address") }
	static var cardGateway: String { String(localized: "Gateway", bundle: bundle, comment: "Menu row label for the default gateway") }
	static var cardDuplexMode: String { String(localized: "Duplex Mode", bundle: bundle, comment: "Menu row label for the link duplex") }
	static var cardLinkSpeed: String { String(localized: "Link Speed", bundle: bundle, comment: "Menu card title for the negotiated speed") }

	static var fieldIPv4Address: String { String(localized: "IPv4 Address", bundle: bundle, comment: "List row label for the IPv4 address") }
	static var fieldIPv6Address: String { String(localized: "IPv6 Address", bundle: bundle, comment: "List row label for the IPv6 address") }
	static var fieldNegotiatingSpeed: String { String(localized: "Negotiating Speed", bundle: bundle, comment: "List row label for the negotiated link speed") }

	static var disconnectedTitle: String { String(localized: "No Ethernet connection.", bundle: bundle) }
	static var disconnectedMessage: String { String(localized: "Connect an Ethernet cable to see live stats.", bundle: bundle) }

	// MARK: - Values

	static var connected: String { String(localized: "Connected", bundle: bundle, comment: "Link status") }
	static var disconnected: String { String(localized: "Disconnected", bundle: bundle, comment: "Link status and connection type") }

	// MARK: - Settings shell

	static var paneGeneral: String { String(localized: "General", bundle: bundle, comment: "Settings category and window title") }
	static var paneAppearance: String { String(localized: "Appearance", bundle: bundle, comment: "Settings category and window title") }
	static var paneUsage: String { String(localized: "Usage", bundle: bundle, comment: "Settings category and window title") }
	static var paneUpdates: String { String(localized: "Updates", bundle: bundle, comment: "Settings category and window title") }

	// MARK: - General settings

	static var sectionSystem: String { String(localized: "System", bundle: bundle, comment: "Settings section and language option that follows macOS") }
	static var startAtLogin: String { String(localized: "Start at login", bundle: bundle) }
	static var language: String { String(localized: "Language", bundle: bundle, comment: "Language picker label") }
	static var languageSystem: String { String(localized: "System", bundle: bundle, comment: "Settings section and language option that follows macOS") }
	static var loginEnableFailed: String { String(localized: "Couldn't turn on Start at login. Check System Settings → General → Login Items.", bundle: bundle) }
	static var loginDisableFailed: String { String(localized: "Couldn't turn off Start at login. Check System Settings → General → Login Items.", bundle: bundle) }
	static var sectionEthernet: String { String(localized: "Ethernet", bundle: bundle, comment: "Settings section") }
	static var turnOffWiFi: String { String(localized: "Turn off Wi-Fi when Ethernet is connected", bundle: bundle) }
	static var turnOffWiFiDescription: String { String(localized: "Frees the Wi-Fi radio while wired. AirDrop, AirPlay, Handoff, and Wi-Fi VPNs stop working while it's off.", bundle: bundle) }
	static var sectionNotifications: String { String(localized: "Notifications", bundle: bundle, comment: "Settings section") }
	static var enableNotifications: String { String(localized: "Enable notifications", bundle: bundle) }
	static var enableNotificationsDescription: String { String(localized: "Alert when losing connection, half-duplex, or link speed fallback. They will not be used for any advertising purposes.", bundle: bundle) }
	static var notifyConnection: String { String(localized: "Connect / disconnect", bundle: bundle) }
	static var notifyHalfDuplex: String { String(localized: "Half-duplex detected", bundle: bundle) }
	static var notifySpeedFallback: String { String(localized: "Link speed fallback", bundle: bundle) }
	static var notificationsDenied: String { String(localized: "Denied in System Settings → Notifications.", bundle: bundle) }
	static var notificationPermissionFailed: String { String(localized: "Couldn't request notification permission. Check System Settings → Notifications.", bundle: bundle) }

	// MARK: - Memory guard

	static var sectionPerformance: String { String(localized: "Performance", bundle: bundle, comment: "Settings section") }
	static var memoryWarningThreshold: String { String(localized: "Memory warning", bundle: bundle, comment: "Restart prompt threshold picker") }
	static var memoryWarningThresholdDescription: String { String(localized: "Ask to restart when memory use goes above this.", bundle: bundle) }
	static var memoryWarningOff: String { String(localized: "Off", bundle: bundle, comment: "Memory warning threshold picker: no prompt") }
	static var memoryWarningTitle: String { String(localized: "Ethernet Monitor is using a lot of memory", bundle: bundle) }
	static var restartNow: String { String(localized: "Restart Now", bundle: bundle) }
	static var later: String { String(localized: "Later", bundle: bundle) }
	static var turnOffMemoryWarnings: String { String(localized: "Turn Off Warnings", bundle: bundle) }
	static func memoryWarningBody(usageMB: Int, thresholdMB: Int) -> String {
		let format = String(
			localized: "It is using %1$ld MB, above the %2$ld MB limit. Restarting frees the memory held by windows and charts.",
			bundle: bundle
		)
		return String(format: format, usageMB, thresholdMB)
	}

	// MARK: - Appearance settings

	static var sectionMenuBar: String { String(localized: "Menu Bar", bundle: bundle, comment: "Settings section") }
	static var mode: String { String(localized: "Mode", bundle: bundle, comment: "Menu-bar label mode picker") }
	static var rateFormat: String { String(localized: "Rate format", bundle: bundle) }
	static var units: String { String(localized: "Units", bundle: bundle, comment: "Throughput unit picker") }
	static var linkSpeedFormat: String { String(localized: "Link speed format", bundle: bundle) }
	static var preview: String { String(localized: "Preview", bundle: bundle, comment: "Menu-bar label preview") }
	static var sectionStatusSymbols: String { String(localized: "Status Symbols", bundle: bundle, comment: "Settings section") }
	static var iconPreview: String { String(localized: "Icon Preview", bundle: bundle) }
	static var sectionMenuLayout: String { String(localized: "Menu Layout", bundle: bundle, comment: "Settings section") }
	static var style: String { String(localized: "Style", bundle: bundle, comment: "Menu layout picker") }
	static var sectionGraph: String { String(localized: "Graph", bundle: bundle, comment: "Settings section") }
	static var showLiveGraph: String { String(localized: "Show live graph", bundle: bundle) }
	static var updateSpeed: String { String(localized: "Update speed", bundle: bundle) }
	static var graphSamples: String { String(localized: "Samples", bundle: bundle, comment: "Graph detail picker: number of plotted points") }
	static var updateSpeedUltraFast: String { String(localized: "Ultra-fast (0.25s)", bundle: bundle) }
	static var updateSpeedFast: String { String(localized: "Fast (0.5s)", bundle: bundle) }
	static var updateSpeedNormal: String { String(localized: "Normal (1s)", bundle: bundle) }
	static var updateSpeedPowerSaver: String { String(localized: "Power saver (2s)", bundle: bundle) }
	static var graphFootnote: String { String(localized: "Faster updates feel smoother but wake CPU more often. Affects live graph and menu bar metrics.", bundle: bundle) }

	// MARK: - Usage settings

	static var collectingData: String { String(localized: "Collecting data", bundle: bundle) }
	static var collectingDataDescription: String { String(localized: "Totals, peaks, and graphs appear after the first samples. Only traffic while Ethernet Monitor is running is counted.", bundle: bundle) }
	static var trackingOff: String { String(localized: "Tracking is off", bundle: bundle) }
	static var trackingOffDescription: String { String(localized: "Turn on Track usage history below to start collecting totals and peaks.", bundle: bundle) }
	static var sectionTracking: String { String(localized: "Tracking", bundle: bundle, comment: "Settings section") }
	static var clearUsageHistoryQuestion: String { String(localized: "Clear usage history?", bundle: bundle) }
	static var clearHistory: String { String(localized: "Clear history", bundle: bundle) }
	static var cancel: String { String(localized: "Cancel", bundle: bundle) }
	static var clearHistoryMessage: String { String(localized: "This deletes every recorded total and peak. It can't be undone.", bundle: bundle) }
	static var period: String { String(localized: "Period", bundle: bundle, comment: "Usage window picker") }
	static var mostActiveDay: String { String(localized: "MOST ACTIVE DAY", bundle: bundle) }
	static var peakHour: String { String(localized: "PEAK HOUR", bundle: bundle) }
	static var totalData: String { String(localized: "TOTAL DATA", bundle: bundle) }
	static var yourDataUsage: String { String(localized: "YOUR DATA USAGE", bundle: bundle) }
	static var dataUsageByDay: String { String(localized: "Data usage by day", bundle: bundle, comment: "Accessibility label for the usage chart") }
	static var trackUsageHistory: String { String(localized: "Track usage history", bundle: bundle) }
	static var trackUsageHistoryDescription: String { String(localized: "Records totals and peak rates in the background. Data stays on this Mac.", bundle: bundle) }
	static var sampleEvery: String { String(localized: "Sample every", bundle: bundle) }
	static var sampleThirtySeconds: String { String(localized: "30 seconds", bundle: bundle) }
	static var sampleOneMinute: String { String(localized: "1 minute", bundle: bundle) }
	static var sampleTwoMinutes: String { String(localized: "2 minutes", bundle: bundle) }
	static var samplingFootnote: String { String(localized: "Only traffic while Ethernet Monitor is running is counted. Faster sampling catches shorter peaks but wakes the CPU more often.", bundle: bundle) }
	static var clearUsageHistory: String { String(localized: "Clear usage history", bundle: bundle) }
	static var chartDownloaded: String { String(localized: "Downloaded", bundle: bundle, comment: "Usage chart metric") }
	static var chartUploaded: String { String(localized: "Uploaded", bundle: bundle, comment: "Usage chart metric") }
	static var chartAxisDay: String { String(localized: "Day", bundle: bundle, comment: "Usage chart axis") }
	static var chartAxisVolume: String { String(localized: "Volume", bundle: bundle, comment: "Usage chart axis") }
	static var chartAxisTime: String { String(localized: "Time", bundle: bundle, comment: "Live rate chart axis") }
	static var chartAxisRate: String { String(localized: "Rate", bundle: bundle, comment: "Live rate chart axis") }
	static var sampling: String { String(localized: "Sampling…", bundle: bundle, comment: "Shown until the rate graph has two samples") }

	// MARK: - Update settings

	static var sectionAutomaticUpdates: String { String(localized: "Automatic Updates", bundle: bundle, comment: "Settings section") }
	static var autoCheckForUpdates: String { String(localized: "Automatically check for updates in the background", bundle: bundle) }
	static var autoDownloadAndInstallUpdates: String { String(localized: "Automatically download and install updates", bundle: bundle) }
	static var autoDownloadDescription: String { String(localized: "Downloads in the background and installs when you quit.", bundle: bundle) }
	static var sectionVersion: String { String(localized: "Version", bundle: bundle, comment: "Settings section") }
	static var currentVersion: String { String(localized: "Current version", bundle: bundle) }
	static var upToDate: String { String(localized: "Up-to-date", bundle: bundle) }
	static var notCheckedYet: String { String(localized: "Not checked yet", bundle: bundle) }
	static var checkingForUpdates: String { String(localized: "Checking for updates…", bundle: bundle) }
	static var updateCheckFailed: String { String(localized: "Couldn't check for updates.", bundle: bundle) }
	static var checkForUpdates: String { String(localized: "Check for updates", bundle: bundle) }
	static var checkForUpdatesMenu: String { String(localized: "Check for Updates…", bundle: bundle) }
	static var checkNow: String { String(localized: "Check now", bundle: bundle) }
	static var sectionAdvanced: String { String(localized: "Advanced", bundle: bundle, comment: "Settings section") }
	static var betaUpdates: String { String(localized: "Beta updates", bundle: bundle) }
	static var betaConfirmTitle: String { String(localized: "Turn on beta updates?", bundle: bundle) }
	static var turnOn: String { String(localized: "Turn On", bundle: bundle) }
	static var betaConfirmMessage: String { String(localized: "You can experience every latest features before other users. However, it is unstable and may contain bugs. Use with caution.", bundle: bundle) }

	// MARK: - About

	static var aboutTagline: String { String(localized: "Live Ethernet status, rates\nand link health for your Mac.", bundle: bundle) }
	static var github: String { String(localized: "GitHub", bundle: bundle, comment: "Link to the project's GitHub page; keep untranslated") }
	static var copyright: String {
		let year = Calendar.current.component(.year, from: Date())
		return String(
			format: String(localized: "© %ld Ngoc Hari", bundle: bundle, comment: "Copyright notice; the year is filled in automatically"),
			year
		)
	}
	static var credit: String { String(localized: "Developed by a Hanoian student.", bundle: bundle) }

	// MARK: - Notifications

	static var halfDuplexNotificationBody: String { String(localized: "The Ethernet link fell back to half-duplex. Double-check your converter or Ethernet cable.", bundle: bundle) }
	static var speedDowngradedNotificationTitle: String { String(localized: "Link speed downgraded", bundle: bundle) }

	// MARK: - Wi-Fi handoff errors

	static var wifiDisableFailed: String { String(localized: "Couldn't turn Wi-Fi off. Check that Ethernet Monitor can control Wi-Fi.", bundle: bundle) }
	static var wifiRestoreFailed: String { String(localized: "Couldn't turn Wi-Fi back on. Switch it on from the menu bar.", bundle: bundle) }

	// MARK: - Network log

	static var networkLogWindow: String { String(localized: "Network Log", bundle: bundle, comment: "Network log window title") }
	static var openNetworkLog: String { String(localized: "Open Network Log", bundle: bundle, comment: "Accessibility label for the network log button") }
	static var networkLogEmpty: String { String(localized: "No events yet.", bundle: bundle, comment: "Empty network log") }
	static var networkLogClear: String { String(localized: "Clear Log", bundle: bundle, comment: "Network log clear button") }
	static var networkLogClearQuestion: String { String(localized: "Clear the network log?", bundle: bundle) }
	static var networkLogClearMessage: String { String(localized: "This deletes every recorded event. It can't be undone.", bundle: bundle) }

	static func networkLogRetention(_ count: Int) -> String {
		String(format: String(localized: "Newest %ld events", bundle: bundle), count)
	}

	static func networkLogMessage(_ event: NetworkLogEvent) -> String {
		switch event {
		case .connected(let type, let interface):
			return String(
				format: String(localized: "Connected via %@ (%@).", bundle: bundle),
				type.displayName,
				interface
			)
		case .disconnected(let interface):
			return disconnectedNotificationBody(interface: interface)
		case .interfaceChanged(let from, let to):
			return String(
				format: String(localized: "Interface changed from %@ to %@.", bundle: bundle),
				from,
				to
			)
		case .duplexChanged(let from, let to):
			return String(
				format: String(localized: "Duplex changed from %@ to %@.", bundle: bundle),
				from.displayDuplexMode,
				to.displayDuplexMode
			)
		case .speedChanged(let from, let to):
			return String(
				format: String(localized: "Link speed changed from %@ to %@.", bundle: bundle),
				from.displayNegotiatingSpeed,
				to.displayNegotiatingSpeed
			)
		case .wifiHandoffFailed:
			return String(localized: "Wi-Fi hand-off failed.", bundle: bundle)
		case .ping(let target, let result):
			return String(
				format: String(localized: "Ping %@: %@", bundle: bundle),
				target,
				pingSummary(result)
			)
		}
	}

	// MARK: - Ping

	static var sectionPing: String { String(localized: "Ping", bundle: bundle, comment: "Settings section for the ping address") }
	static var pingAddress: String { String(localized: "Address", bundle: bundle, comment: "Ping target field label") }
	static var pingAddressPrompt: String { String(localized: "Default gateway", bundle: bundle, comment: "Ping target field placeholder; empty means the gateway") }
	static var pingAddressDescription: String { String(localized: "Leave empty to ping the default gateway, or enter a hostname or IP address.", bundle: bundle) }
	static var pingAddressInvalid: String { String(localized: "Enter a valid hostname or IP address.", bundle: bundle) }

	static var cardLatency: String { String(localized: "Latency", bundle: bundle, comment: "Menu card title for the ping result") }
	static var pingButton: String { String(localized: "Ping", bundle: bundle, comment: "Ping button title") }
	static var pingInProgress: String { String(localized: "Pinging…", bundle: bundle, comment: "Ping run in progress") }
	static var pingNotMeasured: String { String(localized: "Not measured", bundle: bundle, comment: "No ping has run yet") }
	static var pingNoTarget: String { String(localized: "No gateway to ping", bundle: bundle, comment: "Ping button help while offline or without a gateway") }
	static var pingInvalidTarget: String { String(localized: "Invalid ping address", bundle: bundle, comment: "Ping button help when the Settings address is invalid") }
	static var pingTimedOut: String { String(localized: "Timed out", bundle: bundle, comment: "Ping failure: no answer before the timeout") }
	static var pingUnreachable: String { String(localized: "No response", bundle: bundle, comment: "Ping failure: no replies") }
	static var pingCouldNotRun: String { String(localized: "Couldn't run ping", bundle: bundle, comment: "Ping failure: helper could not start") }

	static func pingGatewayHelp(_ target: String) -> String {
		String(format: String(localized: "Ping the gateway %@", bundle: bundle), target)
	}

	static func pingHostHelp(_ target: String) -> String {
		String(format: String(localized: "Ping %@", bundle: bundle), target)
	}

	static func pingSummary(_ result: PingResult) -> String {
		if let failure = result.failure {
			switch failure {
			case .timedOut:
				return pingTimedOut
			case .unreachable:
				return pingUnreachable
			case .couldNotRun:
				return pingCouldNotRun
			}
		}
		let latency = String(
			format: String(localized: "%@ ms", bundle: bundle),
			String(format: "%.0f", result.averageMilliseconds ?? 0)
		)
		guard result.packetLoss > 0 else {
			return latency
		}
		let loss = String(
			format: String(localized: "%ld%% lost", bundle: bundle),
			Int((result.packetLoss * 100).rounded())
		)
		return "\(latency) · \(loss)"
	}

	// MARK: - Composed strings

	static func aboutVersion(_ version: String, build: String) -> String {
		String(format: String(localized: "Version %@ (%@)", bundle: bundle), version, build)
	}

	static func lastChecked(_ date: String) -> String {
		String(format: String(localized: "Last checked: %@", bundle: bundle), date)
	}

	static func updateAvailable(_ version: String) -> String {
		String(format: String(localized: "Update available: %@", bundle: bundle), version)
	}

	static func downloadingUpdate(_ version: String) -> String {
		String(format: String(localized: "Downloading %@…", bundle: bundle), version)
	}

	static func installingUpdate(_ version: String) -> String {
		String(format: String(localized: "Installing %@…", bundle: bundle), version)
	}

	static func menuBarRates(download: String, upload: String) -> String {
		String(format: String(localized: "Download %@, upload %@", bundle: bundle), download, upload)
	}

	static func menuBarLinkSpeed(_ speed: String) -> String {
		String(format: String(localized: "Link speed %@", bundle: bundle), speed)
	}

	static func dataUsageSummary(downloaded: String, uploaded: String) -> String {
		String(format: String(localized: "Downloaded %@, uploaded %@.", bundle: bundle), downloaded, uploaded)
	}

	static func peakDownload(rate: String, date: String) -> String {
		String(format: String(localized: "Peak download %@ · %@", bundle: bundle), rate, date)
	}

	static func peakUpload(rate: String, date: String) -> String {
		String(format: String(localized: "Peak upload %@ · %@", bundle: bundle), rate, date)
	}

	static func speedDowngradedNotificationBody(interface: String, from previous: String, to current: String) -> String {
		String(format: String(localized: "%@: %@ → %@", bundle: bundle), interface, previous, current)
	}

	static func connectedNotificationBody(type: String, interface: String) -> String {
		String(format: String(localized: "Now connected via %@ (%@).", bundle: bundle), type, interface)
	}

	static func disconnectedNotificationBody(interface: String) -> String {
		String(format: String(localized: "%@ went offline.", bundle: bundle), interface)
	}

	static func rateAccessibilityLabel(_ direction: String) -> String {
		String(format: String(localized: "%@ rate", bundle: bundle), direction)
	}
}
