//
//  PathMonitorService.swift
//  Ethernet Monitor
//
//  NWPathMonitor wrapper plus pure path-classification helpers.
//

import Foundation
import Network

protocol PathMonitoring: AnyObject, Sendable {
	func start(queue: DispatchQueue, handler: @escaping (NWPath) -> Void)
	func cancel()
}

final class SystemPathMonitor: PathMonitoring, @unchecked Sendable {
	// NWPathMonitor is Sendable + thread-safe, so the handle is accessible
	// from any isolation domain (notably: deinit, which is nonisolated).
	private nonisolated let monitor: NWPathMonitor

	init(monitor: NWPathMonitor = NWPathMonitor()) {
		self.monitor = monitor
	}

	deinit {
		// Explicit cancel: deinit is nonisolated, so the facade can't do this.
		monitor.cancel()
	}

	func start(queue: DispatchQueue, handler: @escaping (NWPath) -> Void) {
		monitor.pathUpdateHandler = handler
		monitor.start(queue: queue)
	}

	nonisolated func cancel() {
		monitor.cancel()
	}
}

// MARK: - Pure path classification

enum PathMonitorHelpers {
	static func connectionType(for path: NWPath) -> ConnectionType {
		if path.usesInterfaceType(.wiredEthernet) {
			return .ethernet
		}
		
		if path.usesInterfaceType(.wifi) {
			return .wifi
		}
		
		if path.usesInterfaceType(.cellular) {
			return .cellular
		}
		
		return (path.status == .satisfied) ? .other : .disconnected
	}

	static func interfaceName(for path: NWPath) -> String {
		let priority: (NWInterface.InterfaceType) -> Int = { type in
			switch type {
			case .wiredEthernet:
				return 0
			case .wifi:
				return 1
			case .cellular:
				return 2
			default:
				return 3
			}
		}
		return path.availableInterfaces
			.filter { path.usesInterfaceType($0.type) }
			.sorted { priority($0.type) < priority($1.type) }
			.first?.name ?? "-"
	}

	static func status(for path: NWPath) -> Status {
		path.status == .satisfied ? .connected : .disconnected
	}
}
