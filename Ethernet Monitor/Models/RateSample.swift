//
//  RateSample.swift
//  Ethernet Monitor
//
//  One throughput sample (bytes/sec) for the live graph history.
//

import Foundation

struct RateSample: Identifiable {
	let id = UUID()
	let date: Date
	let download: Double // bytes/sec
	let upload: Double // bytes/sec
}

enum RateHistory {
	/// Stride history down to `maxPoints` for cheaper chart rendering,
	/// always keeping the first and last samples.
	static func downsampled(_ samples: [RateSample], maxPoints: Int) -> [RateSample] {
		guard maxPoints > 1, samples.count > maxPoints else {
			return samples
		}
		let step = Double(samples.count - 1) / Double(maxPoints - 1)
		var result: [RateSample] = []
		result.reserveCapacity(maxPoints)
		for index in 0..<maxPoints {
			let source = Int((Double(index) * step).rounded())
			result.append(samples[min(source, samples.count - 1)])
		}
		return result
	}
}
