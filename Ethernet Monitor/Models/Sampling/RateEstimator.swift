//
//  RateEstimator.swift
//  Ethernet Monitor
//
//  The one place that decides what a counter delta means.
//

import Foundation

/// Turns successive counter reads into per-interval deltas.
///
/// The order matters: a missing baseline starts one; a lower counter means the
/// interface reset, so neither the old nor the new total is meaningful; a gap
/// keeps the byte totals but reports no rate, because a stalled read is real
/// traffic but not a real sustained rate.
nonisolated struct RateEstimator {
	/// Expected time between reads; only used to size the gap window.
	var interval: TimeInterval

	/// A read this many intervals late is a stall, not a sustained rate.
	static let gapMultiplier: Double = 3
	/// Floor for the gap window, so a short interval can't discard every stall.
	static let minimumGap: TimeInterval = 2

	private var last: ByteCounterReading?

	init(interval: TimeInterval) {
		self.interval = interval
	}

	mutating func reset() {
		last = nil
	}

	/// A nil reading means the read failed, so the baseline stays put and no
	/// sample is emitted; the next good read spans both intervals.
	mutating func consume(_ reading: ByteCounterReading?) -> SamplingResult? {
		guard let reading else {
			return nil
		}
		let previous = last
		last = reading
		guard let previous else {
			return .baseline
		}
		guard reading.counts.received >= previous.counts.received,
			reading.counts.sent >= previous.counts.sent else {
			return .baseline
		}

		let downloaded = reading.counts.received - previous.counts.received
		let uploaded = reading.counts.sent - previous.counts.sent
		let elapsed = reading.uptime - previous.uptime
		let wallElapsed = reading.date.timeIntervalSince(previous.date)
		let limit = max(Self.minimumGap, interval * Self.gapMultiplier)
		// A pause in the monotonic clock means sleep; a wall-clock jump on its
		// own means the date changed, and either way the rate would be fiction.
		let isGap = elapsed <= 0 || elapsed > limit || wallElapsed > limit

		return .sample(
			CounterDelta(
				downloaded: downloaded,
				uploaded: uploaded,
				elapsed: elapsed,
				date: reading.date,
				downloadRate: isGap ? nil : Double(downloaded) / elapsed,
				uploadRate: isGap ? nil : Double(uploaded) / elapsed
			)
		)
	}
}
