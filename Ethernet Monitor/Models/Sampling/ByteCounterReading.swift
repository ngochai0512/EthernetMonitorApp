//
//  ByteCounterReading.swift
//  Ethernet Monitor
//
//  Counter values and per-interval deltas shared by both samplers.
//

import Foundation

/// Byte totals for one interface at one instant.
nonisolated struct InterfaceByteCounts: Equatable, Sendable {
	let received: UInt64
	let sent: UInt64
}

/// One counter read, stamped with both clocks the rate math needs.
nonisolated struct ByteCounterReading: Equatable, Sendable {
	let counts: InterfaceByteCounts
	/// Wall clock, used only to spot a clock jump or a sleep.
	let date: Date
	/// Monotonic clock; unlike `date` it can't be set backwards.
	let uptime: TimeInterval
}

/// One interval between two reads; rates are nil when the gap was too long.
nonisolated struct CounterDelta: Equatable, Sendable {
	let downloaded: UInt64
	let uploaded: UInt64
	/// Measured time between the two reads, never the nominal interval.
	let elapsed: TimeInterval
	let date: Date
	let downloadRate: Double?
	let uploadRate: Double?
}

/// What feeding one reading to the estimator produced.
nonisolated enum SamplingResult: Equatable, Sendable {
	/// No rate yet: first read, counter reset, or an unusable clock delta.
	case baseline
	/// A usable interval; the totals are always real, the rates may not be.
	case sample(CounterDelta)
}
