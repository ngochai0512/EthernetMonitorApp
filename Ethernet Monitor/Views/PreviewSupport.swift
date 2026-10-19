//
//  PreviewSupport.swift
//  Ethernet Monitor
//
//  Frozen preview collaborators and seeded monitors (DEBUG only).
//

import Foundation
import Network

#if DEBUG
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

/// Frozen byte counters; a preview never touches the kernel.
struct PreviewByteCountProvider: InterfaceByteCountProviding {
	func counts(for interface: String) async -> InterfaceByteCounts {
		InterfaceByteCounts(received: 1_000_000, sent: 250_000)
	}
}

/// In-memory recap so previews render a populated pane without disk access.
struct PreviewUsageHistoryStore: UsageHistoryStoring {
	let history: UsageHistory

	init(history: UsageHistory = PreviewUsageHistory.seeded()) {
		self.history = history
	}

	func load() async -> UsageHistory {
		history
	}

	func save(_ history: UsageHistory) async {}
}

enum PreviewUsageHistory {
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

/// Frozen, fully-seeded monitors for SwiftUI previews.
@MainActor
enum PreviewMonitors {
	static func connected() -> NetworkMonitor {
		let monitor = NetworkMonitor(
			pathMonitor: PreviewPathMonitor(),
			addressProvider: MockInterfaceAddressProvider(ipv4: "192.168.1.10", ipv6: "fe80::1"),
			mediaProvider: MockMediaInfoProvider(speed: .thousandBaseT, duplex: .full, hardwarePort: "USB 10/100/1000 LAN"),
			gatewayProvider: MockGatewayProvider(gateway: "192.168.1.1"),
			transportProvider: PreviewEthernetTransportProvider(),
			settings: MockAppSettings(),
			notifier: PreviewNotifier(),
			throughput: ThroughputMonitor(interval: 3600),
			usageRecorder: UsageRecorder(
				interval: 3600,
				byteProvider: PreviewByteCountProvider(),
				store: PreviewUsageHistoryStore()
			),
			wifiController: PreviewWiFiController(),
			handoffOwnership: PreviewHandoffOwnership()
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
		monitor.downloadRate = 1_250_000
		monitor.uploadRate = 320_000
		monitor.rateHistory = history()
		return monitor
	}

	static func disconnected() -> NetworkMonitor {
		let monitor = NetworkMonitor(
			pathMonitor: PreviewPathMonitor(),
			transportProvider: PreviewEthernetTransportProvider(),
			settings: MockAppSettings(),
			notifier: PreviewNotifier(),
			throughput: ThroughputMonitor(interval: 3600),
			usageRecorder: UsageRecorder(
				interval: 3600,
				byteProvider: PreviewByteCountProvider(),
				store: PreviewUsageHistoryStore(history: UsageHistory())
			),
			wifiController: PreviewWiFiController(),
			handoffOwnership: PreviewHandoffOwnership()
		)
		monitor.stopByteCounter()
		return monitor
	}

	/// Connected but no samples yet — exercises the "Sampling…" state.
	static func sampling() -> NetworkMonitor {
		let monitor = connected()
		monitor.downloadRate = 0
		monitor.uploadRate = 0
		monitor.rateHistory = []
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
