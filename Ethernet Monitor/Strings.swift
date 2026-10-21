//
//  strings.swift
//  Ethernet Monitor
//
//  Single source of truth for user-facing copy, so translations live in one
//  place instead of scattered through views and services.
//

import Foundation

/// Every user-facing string the views and services render.
///
/// Values resolve through `String(localized:)`; the English text doubles as the
/// localization key, so adding a `Localizable.xcstrings` file to the app target
/// is all it takes to translate the UI. Keep keys stable: changing one drops its
/// existing translation. Measurement formatting (for example "12.4 Mbps") stays
/// with `BandwidthFormatting.swift`, because digits and unit symbols are shared
/// across languages. Model display copy stays on the model types, which remain
/// free of presentation dependencies.
nonisolated enum Strings {
	/// Stand-in when a value is missing; never translated.
	static let placeholder = "—"

	// MARK: - App

	static let appName = String(localized: "Ethernet Monitor", comment: "Product name; keep untranslated")
	static let aboutWindow = String(localized: "About Ethernet Monitor", comment: "About window and app-menu item")
	static let quitApp = String(localized: "Quit Ethernet Monitor", comment: "App-menu item")

	// MARK: - Menu bar and popover header

	static let settings = String(localized: "Settings", comment: "Settings button tooltip")
	static let about = String(localized: "About", comment: "About button tooltip and Settings category")
	static let quit = String(localized: "Quit", comment: "Quit button tooltip")
	static let openSettings = String(localized: "Open Settings", comment: "Accessibility label for the Settings button")
	static let openAbout = String(localized: "Open About", comment: "Accessibility label for the About button")
	static let linkDegraded = String(localized: "Link degraded", comment: "Accessibility label for the degraded-link warning icon")

	static let cardStatus = String(localized: "Status", comment: "Menu row label for the connection state")
	static let cardType = String(localized: "Type", comment: "Menu row label for the active connection type")
	static let cardLiveRate = String(localized: "Live Rate", comment: "Menu card title for the throughput graph")
	static let cardDownload = String(localized: "Download", comment: "Menu row label for incoming traffic")
	static let cardUpload = String(localized: "Upload", comment: "Menu row label for outgoing traffic")
	static let cardInterface = String(localized: "Interface", comment: "Menu row label for the network interface name")
	static let cardAdapter = String(localized: "Adapter", comment: "Menu row label for the Ethernet adapter")
	static let cardIPv4 = String(localized: "IPv4", comment: "Menu card title for the IPv4 address")
	static let cardIPv6 = String(localized: "IPv6", comment: "Menu card title for the IPv6 address")
	static let cardGateway = String(localized: "Gateway", comment: "Menu row label for the default gateway")
	static let cardDuplexMode = String(localized: "Duplex Mode", comment: "Menu row label for the link duplex")
	static let cardLinkSpeed = String(localized: "Link Speed", comment: "Menu card title for the negotiated speed")

	static let fieldIPv4Address = String(localized: "IPv4 Address", comment: "List row label for the IPv4 address")
	static let fieldIPv6Address = String(localized: "IPv6 Address", comment: "List row label for the IPv6 address")
	static let fieldNegotiatingSpeed = String(localized: "Negotiating Speed", comment: "List row label for the negotiated link speed")

	static let disconnectedTitle = String(localized: "No Ethernet connection.")
	static let disconnectedMessage = String(localized: "Connect an Ethernet cable to see live stats.")

	// MARK: - Values

	static let connected = String(localized: "Connected", comment: "Link status")
	static let disconnected = String(localized: "Disconnected", comment: "Link status and connection type")

	// MARK: - Settings shell

	static let paneGeneral = String(localized: "General", comment: "Settings category and window title")
	static let paneAppearance = String(localized: "Appearance", comment: "Settings category and window title")
	static let paneUsage = String(localized: "Usage", comment: "Settings category and window title")
	static let paneUpdates = String(localized: "Updates", comment: "Settings category and window title")
	static let selectCategory = String(localized: "Select a category", comment: "Empty settings detail")

	// MARK: - General settings

	static let sectionSystem = String(localized: "System", comment: "Settings section")
	static let startAtLogin = String(localized: "Start at login")
	static let loginEnableFailed = String(localized: "Couldn't turn on Start at login. Check System Settings → General → Login Items.")
	static let loginDisableFailed = String(localized: "Couldn't turn off Start at login. Check System Settings → General → Login Items.")
	static let sectionEthernet = String(localized: "Ethernet", comment: "Settings section")
	static let turnOffWiFi = String(localized: "Turn off Wi-Fi when Ethernet is connected")
	static let turnOffWiFiDescription = String(localized: "Frees the Wi-Fi radio while wired. AirDrop, AirPlay, Handoff, and Wi-Fi VPNs stop working while it's off.")
	static let sectionNotifications = String(localized: "Notifications", comment: "Settings section")
	static let enableNotifications = String(localized: "Enable notifications")
	static let enableNotificationsDescription = String(localized: "Alert when losing connection, half-duplex, or link speed fallback. They will not be used for any advertising purposes.")
	static let notifyConnection = String(localized: "Connect / disconnect")
	static let notifyHalfDuplex = String(localized: "Half-duplex detected")
	static let notifySpeedFallback = String(localized: "Link speed fallback")
	static let notificationsDenied = String(localized: "Denied in System Settings → Notifications.")
	static let notificationPermissionFailed = String(localized: "Couldn't request notification permission. Check System Settings → Notifications.")

	// MARK: - Appearance settings

	static let sectionMenuBar = String(localized: "Menu Bar", comment: "Settings section")
	static let mode = String(localized: "Mode", comment: "Menu-bar label mode picker")
	static let rateFormat = String(localized: "Rate format")
	static let units = String(localized: "Units", comment: "Throughput unit picker")
	static let linkSpeedFormat = String(localized: "Link speed format")
	static let preview = String(localized: "Preview", comment: "Menu-bar label preview")
	static let sectionStatusSymbols = String(localized: "Status Symbols", comment: "Settings section")
	static let iconPreview = String(localized: "Icon Preview")
	static let sectionMenuLayout = String(localized: "Menu Layout", comment: "Settings section")
	static let style = String(localized: "Style", comment: "Menu layout picker")
	static let sectionGraph = String(localized: "Graph", comment: "Settings section")
	static let showLiveGraph = String(localized: "Show live graph")
	static let updateSpeed = String(localized: "Update speed")
	static let updateSpeedUltraFast = String(localized: "Ultra-fast (0.25s)")
	static let updateSpeedFast = String(localized: "Fast (0.5s)")
	static let updateSpeedNormal = String(localized: "Normal (1s)")
	static let updateSpeedPowerSaver = String(localized: "Power saver (2s)")
	static let graphFootnote = String(localized: "Faster updates feel smoother but wake CPU more often. Affects live graph and menu bar metrics.")

	// MARK: - Usage settings

	static let collectingData = String(localized: "Collecting data")
	static let collectingDataDescription = String(localized: "Totals, peaks, and graphs appear after the first samples. Only traffic while Ethernet Monitor is running is counted.")
	static let trackingOff = String(localized: "Tracking is off")
	static let trackingOffDescription = String(localized: "Turn on Track usage history below to start collecting totals and peaks.")
	static let sectionTracking = String(localized: "Tracking", comment: "Settings section")
	static let clearUsageHistoryQuestion = String(localized: "Clear usage history?")
	static let clearHistory = String(localized: "Clear history")
	static let cancel = String(localized: "Cancel")
	static let clearHistoryMessage = String(localized: "This deletes every recorded total and peak. It can't be undone.")
	static let period = String(localized: "Period", comment: "Usage window picker")
	static let mostActiveDay = String(localized: "MOST ACTIVE DAY")
	static let peakHour = String(localized: "PEAK HOUR")
	static let totalData = String(localized: "TOTAL DATA")
	static let yourDataUsage = String(localized: "YOUR DATA USAGE")
	static let dataUsageByDay = String(localized: "Data usage by day", comment: "Accessibility label for the usage chart")
	static let trackUsageHistory = String(localized: "Track usage history")
	static let trackUsageHistoryDescription = String(localized: "Records totals and peak rates in the background. Data stays on this Mac.")
	static let sampleEvery = String(localized: "Sample every")
	static let sampleThirtySeconds = String(localized: "30 seconds")
	static let sampleOneMinute = String(localized: "1 minute")
	static let sampleTwoMinutes = String(localized: "2 minutes")
	static let samplingFootnote = String(localized: "Only traffic while Ethernet Monitor is running is counted. Faster sampling catches shorter peaks but wakes the CPU more often.")
	static let clearUsageHistory = String(localized: "Clear usage history")
	static let chartDownloaded = String(localized: "Downloaded", comment: "Usage chart metric")
	static let chartUploaded = String(localized: "Uploaded", comment: "Usage chart metric")
	static let chartAxisDay = String(localized: "Day", comment: "Usage chart axis")
	static let chartAxisVolume = String(localized: "Volume", comment: "Usage chart axis")
	static let chartAxisTime = String(localized: "Time", comment: "Live rate chart axis")
	static let chartAxisRate = String(localized: "Rate", comment: "Live rate chart axis")
	static let sampling = String(localized: "Sampling…", comment: "Shown until the rate graph has two samples")

	// MARK: - Update settings

	static let sectionAutomaticUpdates = String(localized: "Automatic Updates", comment: "Settings section")
	static let autoCheckForUpdates = String(localized: "Automatically check for updates in the background")
	static let autoDownloadUpdates = String(localized: "Automatically download updates")
	static let autoInstallUpdates = String(localized: "Automatically install updates")
	static let autoInstallDescription = String(localized: "Download requires check; install requires download.")
	static let sectionVersion = String(localized: "Version", comment: "Settings section")
	static let currentVersion = String(localized: "Current version")
	static let upToDate = String(localized: "Up-to-date")
	static let checkForUpdates = String(localized: "Check for updates")
	static let checkNow = String(localized: "Check now")
	static let sectionAdvanced = String(localized: "Advanced", comment: "Settings section")
	static let betaUpdates = String(localized: "Beta updates")
	static let betaConfirmTitle = String(localized: "Turn on beta updates?")
	static let turnOn = String(localized: "Turn On")
	static let betaConfirmMessage = String(localized: "You can experience every latest features before other users. However, it is unstable and may contain bugs. Use with caution.")

	// MARK: - About

	static let aboutTagline = String(localized: "Live Ethernet status, rates\nand link health for your Mac.")
	static let copyright = String(localized: "© 2026 Ngoc Hari")
	static let credit = String(localized: "Built by a Hanoian student.")

	// MARK: - Notifications

	static let halfDuplexNotificationBody = String(localized: "The Ethernet link fell back to half-duplex. Double-check your converter or Ethernet cable.")
	static let speedDowngradedNotificationTitle = String(localized: "Link speed downgraded")
	// MARK: - Wi-Fi handoff errors

	static let wifiDisableFailed = String(localized: "Couldn't turn Wi-Fi off. Check that Ethernet Monitor can control Wi-Fi.")
	static let wifiRestoreFailed = String(localized: "Couldn't turn Wi-Fi back on. Switch it on from the menu bar.")

	// MARK: - Composed strings

	static func aboutVersion(_ version: String, build: String) -> String {
		String(localized: "Version \(version) (\(build))")
	}

	static func lastChecked(_ date: String) -> String {
		String(localized: "Last checked: \(date)")
	}

	static func menuBarRates(download: String, upload: String) -> String {
		String(localized: "Download \(download), upload \(upload)")
	}

	static func menuBarLinkSpeed(_ speed: String) -> String {
		String(localized: "Link speed \(speed)")
	}

	static func dataUsageSummary(downloaded: String, uploaded: String) -> String {
		String(localized: "Downloaded \(downloaded), uploaded \(uploaded).")
	}

	static func peakDownload(rate: String, date: String) -> String {
		String(localized: "Peak download \(rate) · \(date)")
	}

	static func peakUpload(rate: String, date: String) -> String {
		String(localized: "Peak upload \(rate) · \(date)")
	}

	static func speedDowngradedNotificationBody(interface: String, from previous: String, to current: String) -> String {
		String(localized: "\(interface): \(previous) → \(current)")
	}

	static func connectedNotificationBody(type: String, interface: String) -> String {
		String(localized: "Now connected via \(type) (\(interface)).")
	}

	static func disconnectedNotificationBody(interface: String) -> String {
		String(localized: "\(interface) went offline.")
	}

	static func rateAccessibilityLabel(_ direction: String) -> String {
		String(localized: "\(direction) rate")
	}
}
