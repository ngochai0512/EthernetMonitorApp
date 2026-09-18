//
//  PreviewSupport.swift
//  Ethernet Monitor
//

import Foundation
import Network

#if DEBUG
/// Preview-only collaborators: fully frozen, never touch the system.
/// (Previews must not boot a live NWPathMonitor / timer / subprocesses.)
final class PreviewPathMonitor: PathMonitoring, @unchecked Sendable {
	func start(queue: DispatchQueue, handler: @escaping (NWPath) -> Void) {}
	func cancel() {}
}

final class PreviewNotifier: NotificationDispatching, @unchecked Sendable {
	func notify(title: String, body: String) {}
}

/// Frozen, fully-seeded monitors for SwiftUI previews.
@MainActor
enum PreviewMonitors {
	static func connected() -> NetworkMonitor {
		let monitor = NetworkMonitor(
			pathMonitor: PreviewPathMonitor(),
			addressProvider: MockInterfaceAddressProvider(ipv4: "192.168.1.10", ipv6: "fe80::1"),
			mediaProvider: MockMediaInfoProvider(result: (.thousandBaseT, .full)),
			gatewayProvider: MockGatewayProvider(gateway: "192.168.1.1"),
			settings: MockAppSettings(),
			notifier: PreviewNotifier(),
			throughput: ThroughputMonitor(interval: 3600)
		)
		monitor.stopByteCounter() // freeze: init auto-starts the timer
		monitor.isConnected = .connected
		monitor.connectionType = .ethernet
		monitor.interfaceName = "en7"
		monitor.ipv4Address = "192.168.1.10"
		monitor.ipv6Address = "fe80::1"
		monitor.gateway = "192.168.1.1"
		monitor.negotiatedSpeed = .thousandBaseT
		monitor.duplexMode = .full
		monitor.downloadRate = 1_250_000
		monitor.uploadRate = 320_000
		monitor.rateHistory = history()
		return monitor
	}

	static func disconnected() -> NetworkMonitor {
		let monitor = NetworkMonitor(
			pathMonitor: PreviewPathMonitor(),
			settings: MockAppSettings(),
			notifier: PreviewNotifier(),
			throughput: ThroughputMonitor(interval: 3600)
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
