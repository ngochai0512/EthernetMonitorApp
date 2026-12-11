//
//  PreviewSupport.swift
//  Ethernet Monitor
//
//  Frozen preview collaborators and seeded monitors (DEBUG only).
//

import Foundation
import Network

#if DEBUG
/// Frozen updater; previews and UI tests never touch Sparkle.
@MainActor
final class PreviewUpdateController: UpdateControlling {
	var automaticallyChecksForUpdates: Bool
	var automaticallyDownloadsUpdates: Bool
	var canCheckForUpdates: Bool
	var lastUpdateCheckDate: Date?
	var status: UpdateStatus
	var onChange: (() -> Void)?

	init(
		automaticallyChecksForUpdates: Bool = false,
		automaticallyDownloadsUpdates: Bool = false,
		canCheckForUpdates: Bool = true,
		lastUpdateCheckDate: Date? = nil,
		status: UpdateStatus = .idle
	) {
		self.automaticallyChecksForUpdates = automaticallyChecksForUpdates
		self.automaticallyDownloadsUpdates = automaticallyDownloadsUpdates
		self.canCheckForUpdates = canCheckForUpdates
		self.lastUpdateCheckDate = lastUpdateCheckDate
		self.status = status
	}

	func checkForUpdates() {
		status = .upToDate
		lastUpdateCheckDate = Date()
		onChange?()
	}

	func resetUpdateCycleAfterShortDelay() {}
}

@MainActor
enum PreviewUpdates {
	static let coordinator = UpdateCoordinator(controller: PreviewUpdateController())
}

/// Frozen preview collaborators; never touch the system.
final class PreviewPathMonitor: PathMonitoring, @unchecked Sendable {
	func start(queue: DispatchQueue, handler: @escaping (NWPath) -> Void) {}
	func cancel() {}
}

final class PreviewNotifier: NotificationDispatching, @unchecked Sendable {
	func notify(title: String, body: String) {}
}

/// Frozen Wi-Fi control; a preview never touches the real radio.
final class PreviewWiFiController: WiFiControlling, @unchecked Sendable {
	func isPoweredOn() async -> Bool? { nil }

	func setPowered(_ on: Bool) async -> WiFiPowerResult { .noWiFiHardware }

	func setPoweredSynchronously(_ on: Bool) -> WiFiPowerResult { .noWiFiHardware }
}

/// Frozen transport lookup; a preview never walks the IORegistry.
struct PreviewEthernetTransportProvider: EthernetTransportProviding {
	func transport(forInterface interface: String) async -> EthernetTransport { .unknown }
}

/// Frozen ownership memory; a preview never touches UserDefaults.
struct PreviewHandoffOwnership: HandoffOwnershipStoring {
	func hasDisabledWiFi() -> Bool { false }

	func setHasDisabledWiFi(_ value: Bool) {}
}

/// Frozen addresses; a preview never reads the interface list.
struct PreviewAddressProvider: InterfaceAddressProviding {
	func ipAddress(for interface: String) async -> (ipv4: String?, ipv6: String?) {
		("192.168.1.10", "fe80::1")
	}
}

/// Frozen media info; a preview never shells out to `networksetup`.
struct PreviewMediaInfoProvider: MediaInfoProviding {
	func fetch(interface: String) async -> MediaInfo {
		MediaInfo(speed: .thousandBaseT, duplex: .full, hardwarePort: "USB 10/100/1000 LAN")
	}

	func parse(_ output: String) -> (speed: String?, duplex: String?, hardwarePort: String?) {
		(nil, nil, nil)
	}

	func duplexEnum(from raw: String?) -> DuplexMode {
		.unknown
	}

	func speedEnum(from raw: String?) -> NegotiatingSpeed {
		.unknown
	}
}

/// Frozen gateway; a preview never runs `route`.
struct PreviewGatewayProvider: GatewayProviding {
	func fetch() async -> String {
		"192.168.1.1"
	}

	func parse(_ output: String) -> String {
		"192.168.1.1"
	}
}

/// Frozen settings; a preview never reads UserDefaults.
struct PreviewSettings: AppSettingsProviding {
	var graphInterval: TimeInterval = 0.5
	var disableWiFiOnEthernet = false
	var trackUsageHistory = false
	var usageInterval: TimeInterval = 60
	var memoryWarningThresholdMB = 150
	var pingTarget = ""

	var shouldNotifyConnection: Bool { false }
	var shouldNotifyHalfDuplex: Bool { false }
	var shouldNotifySpeedFallback: Bool { false }
}

/// Frozen byte counters; a preview never touches the kernel.
struct PreviewByteCountProvider: InterfaceByteCountProviding {
	func counts(for interface: String) -> ByteCounterReading? {
		ByteCounterReading(
			counts: InterfaceByteCounts(received: 1_000_000, sent: 250_000),
			date: Date(),
			uptime: ProcessInfo.processInfo.systemUptime
		)
	}
}

/// In-memory recap so previews render a populated pane without disk access.
nonisolated struct PreviewUsageHistoryStore: UsageHistoryStoring {
	let history: UsageHistory

	init(history: UsageHistory = PreviewUsageHistory.seeded()) {
		self.history = history
	}

	func load() async -> UsageHistory {
		history
	}

	func save(_ history: UsageHistory) {}
}

nonisolated enum PreviewUsageHistory {
	/// A month of shaped totals so the charts have a recognizable silhouette.
	static func seeded(now: Date = .now, calendar: Calendar = .current) -> UsageHistory {
		var history = UsageHistory()
		for index in (0..<30).reversed() {
			let date = calendar.date(byAdding: .day, value: -index, to: now) ?? now
			let factor = 1.0 + Double(index % 7) * 0.35
			history.record(
				downloaded: UInt64(800_000_000 * factor),
				uploaded: UInt64(120_000_000 * factor),
				downloadRate: 12_500_000 * factor,
				uploadRate: 2_100_000 * factor,
				at: date,
				calendar: calendar
			)
		}
		return history
	}
}

/// In-memory event log so previews render without touching disk.
nonisolated struct PreviewNetworkLogStore: NetworkLogStoring {
	let entries: [NetworkLogEntry]

	init(entries: [NetworkLogEntry] = []) {
		self.entries = entries
	}

	func load() async -> [NetworkLogEntry] {
		entries
	}

	func save(_ entries: [NetworkLogEntry]) {}
}

nonisolated enum PreviewNetworkLog {
	static func seeded(now: Date = .now) -> [NetworkLogEntry] {
		[
			NetworkLogEntry(
				date: now.addingTimeInterval(-300),
				level: .warning,
				event: .disconnected(interface: "en0")
			),
			NetworkLogEntry(
				date: now.addingTimeInterval(-240),
				level: .info,
				event: .connected(type: .ethernet, interface: "en7")
			),
			NetworkLogEntry(
				date: now.addingTimeInterval(-120),
				level: .warning,
				event: .speedChanged(from: .thousandBaseT, to: .hundredBaseTX)
			),
			NetworkLogEntry(
				date: now.addingTimeInterval(-30),
				level: .info,
				event: .ping(
					target: "192.168.1.1",
					result: PingResult(
						sent: 3,
						received: 3,
						minimumMilliseconds: 12,
						averageMilliseconds: 14,
						maximumMilliseconds: 18
					)
				)
			)
		]
	}
}

/// Frozen ping; a preview never shells out.
nonisolated struct PreviewPingService: PingProviding {
	func ping(_ host: String) async -> PingResult {
		PingResult(
			sent: 3,
			received: 3,
			minimumMilliseconds: 12,
			averageMilliseconds: 14,
			maximumMilliseconds: 18
		)
	}
}

/// Frozen, fully-seeded monitors for SwiftUI previews.
@MainActor
enum PreviewMonitors {
	static func connected() -> NetworkMonitor {
		let monitor = NetworkMonitor(
			pathMonitor: PreviewPathMonitor(),
			addressProvider: PreviewAddressProvider(),
			mediaProvider: PreviewMediaInfoProvider(),
			gatewayProvider: PreviewGatewayProvider(),
			transportProvider: PreviewEthernetTransportProvider(),
			settings: PreviewSettings(),
			notifier: PreviewNotifier(),
			throughput: ThroughputMonitor(interval: 3600),
			usageRecorder: UsageRecorder(
				interval: 3600,
				byteProvider: PreviewByteCountProvider(),
				store: PreviewUsageHistoryStore()
			),
			wifiController: PreviewWiFiController(),
			handoffOwnership: PreviewHandoffOwnership(),
			logStore: PreviewNetworkLogStore(entries: PreviewNetworkLog.seeded()),
			ping: PreviewPingService()
		)
		monitor.stopByteCounter() // Init auto-starts the timer; freeze it.
		monitor.isConnected = .connected
		monitor.connectionType = .ethernet
		monitor.interfaceName = "en7"
		monitor.ipv4Address = "192.168.1.10"
		monitor.ipv6Address = "fe80::1"
		monitor.gateway = "192.168.1.1"
		monitor.negotiatedSpeed = .thousandBaseT
		monitor.duplexMode = .full
		monitor.hardwarePort = "USB 10/100/1000 LAN"
		monitor.ethernetTransport = EthernetTransport(
			kind: .usbAdapter,
			vendor: "ASIX",
			product: "AX88179B",
			pathSpeed: .superSpeed
		)
		monitor.traffic.downloadRate = 1_250_000
		monitor.traffic.uploadRate = 320_000
		monitor.traffic.rateHistory = history()
		monitor.setPopoverVisible(true) // Popover content only builds while visible.
		return monitor
	}

	static func disconnected() -> NetworkMonitor {
		let monitor = NetworkMonitor(
			pathMonitor: PreviewPathMonitor(),
			transportProvider: PreviewEthernetTransportProvider(),
			settings: PreviewSettings(),
			notifier: PreviewNotifier(),
			throughput: ThroughputMonitor(interval: 3600),
			usageRecorder: UsageRecorder(
				interval: 3600,
				byteProvider: PreviewByteCountProvider(),
				store: PreviewUsageHistoryStore(history: UsageHistory())
			),
			wifiController: PreviewWiFiController(),
			handoffOwnership: PreviewHandoffOwnership(),
			logStore: PreviewNetworkLogStore(),
			ping: PreviewPingService()
		)
		monitor.stopByteCounter()
		monitor.setPopoverVisible(true) // Popover content only builds while visible.
		return monitor
	}

	/// Connected but no samples yet — exercises the "Sampling…" state.
	static func sampling() -> NetworkMonitor {
		let monitor = connected()
		monitor.traffic.downloadRate = 0
		monitor.traffic.uploadRate = 0
		monitor.traffic.rateHistory = []
		return monitor
	}

	static func history(count: Int = 30) -> [RateSample] {
		let now = Date()
		return (0..<count).map { i in
			let t = Double(i) / Double(max(count - 1, 1))
			return RateSample(
				date: now.addingTimeInterval(Double(i - count) * 0.5),
				download: 400_000 + 800_000 * abs(sin(t * .pi * 2)),
				upload: 100_000 + 200_000 * abs(cos(t * .pi * 2))
			)
		}
	}
}
#endif
