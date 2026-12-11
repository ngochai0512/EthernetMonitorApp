//
//  NetworkLogEntry.swift
//  Ethernet Monitor
//
//  One recorded link, hand-off, or ping event.
//

import Foundation

nonisolated enum NetworkLogLevel: String, Codable, Sendable {
	case info
	case warning
	case error
}

/// Typed events keep the log localizable and let the view own the copy.
/// Encoded case names are persisted: never rename a case or an associated
/// value without a migration.
nonisolated enum NetworkLogEvent: Codable, Equatable, Sendable {
	case connected(type: ConnectionType, interface: String)
	case disconnected(interface: String)
	case interfaceChanged(from: String, to: String)
	case duplexChanged(from: DuplexMode, to: DuplexMode)
	case speedChanged(from: NegotiatingSpeed, to: NegotiatingSpeed)
	case wifiHandoffFailed
	case ping(target: String, result: PingResult)
}

nonisolated struct NetworkLogEntry: Codable, Equatable, Identifiable, Sendable {
	let id: UUID
	let date: Date
	let level: NetworkLogLevel
	let event: NetworkLogEvent

	init(
		id: UUID = UUID(),
		date: Date = .now,
		level: NetworkLogLevel,
		event: NetworkLogEvent
	) {
		self.id = id
		self.date = date
		self.level = level
		self.event = event
	}
}
