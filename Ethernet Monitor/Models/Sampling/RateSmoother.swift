//
//  RateSmoother.swift
//  Ethernet Monitor
//
//  Short-window mean of live rates for anything the user reads as text.
//

import Foundation

/// What text surfaces show: the window mean, not the last raw interval.
nonisolated struct DisplayRates: Equatable, Sendable {
	let download: Double
	let upload: Double

	static let zero = DisplayRates(download: 0, upload: 0)
}

/// Averages the last couple of intervals so one bad tick can't flicker the
/// readout, and decays to zero once traffic stops.
nonisolated struct RateSmoother {
	private struct Sample {
		let date: Date
		let download: Double
		let upload: Double
	}

	private let window: TimeInterval
	private var samples: [Sample] = []

	init(interval: TimeInterval) {
		window = max(1, interval * 2)
	}

	mutating func clear() {
		samples.removeAll()
	}

	/// Every tick is added, zeros included, so an idle link averages down.
	mutating func add(download: Double, upload: Double, at date: Date) {
		samples.append(Sample(date: date, download: download, upload: upload))
		prune(at: date)
	}

	/// Mean over the window; zero once every sample has aged out, so an idle
	/// link reads as idle even without new ticks.
	func display(at date: Date) -> DisplayRates {
		let cutoff = date.addingTimeInterval(-window)
		let current = samples.filter { $0.date >= cutoff }
		guard !current.isEmpty else {
			return .zero
		}
		let count = Double(current.count)
		let download = current.reduce(0) { $0 + $1.download } / count
		let upload = current.reduce(0) { $0 + $1.upload } / count
		return DisplayRates(download: download, upload: upload)
	}

	private mutating func prune(at date: Date) {
		let cutoff = date.addingTimeInterval(-window)
		samples.removeAll { $0.date < cutoff }
	}
}
