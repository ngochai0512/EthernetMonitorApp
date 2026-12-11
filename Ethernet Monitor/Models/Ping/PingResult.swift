//
//  PingResult.swift
//  Ethernet Monitor
//
//  Outcome of a short ICMP echo run, plus why it failed.
//

import Foundation

/// Why a ping run produced no usable latency reading.
nonisolated enum PingFailure: String, Codable, Sendable {
	case timedOut
	case unreachable
	case couldNotRun
}

nonisolated struct PingResult: Codable, Equatable, Sendable {
	let sent: Int
	let received: Int
	let minimumMilliseconds: Double?
	let averageMilliseconds: Double?
	let maximumMilliseconds: Double?
	/// Nil on success; set when no reply could be used.
	let failure: PingFailure?

	init(
		sent: Int,
		received: Int,
		minimumMilliseconds: Double? = nil,
		averageMilliseconds: Double? = nil,
		maximumMilliseconds: Double? = nil,
		failure: PingFailure? = nil
	) {
		self.sent = sent
		self.received = received
		self.minimumMilliseconds = minimumMilliseconds
		self.averageMilliseconds = averageMilliseconds
		self.maximumMilliseconds = maximumMilliseconds
		self.failure = failure
	}

	/// 0…1; a run with no packets sent counts as total loss.
	var packetLoss: Double {
		guard sent > 0 else {
			return 1
		}
		return Double(sent - received) / Double(sent)
	}

	var succeeded: Bool {
		failure == nil && received > 0
	}
}
