//
//  BandwidthFormatting.swift
//  Ethernet Monitor
//
//  Bytes/sec rendered as bits/sec or bytes/sec text for menus and graphs.
//

import Foundation

/// Throughput display unit; SI (1000) prefixes only.
enum BandwidthUnit: String, CaseIterable, Identifiable {
	case bits = "bits"
	case bytes = "bytes"

	var id: String { rawValue }

	var title: String {
		self == .bits ? "Bits (Mbps)" : "Bytes (MB/s)"
	}
}

/// One SI ladder of display strings, from whole units up to the largest prefix.
private struct UnitLadder {
	struct Rung {
		let divisor: Double
		let format: String
		/// Compact sub-unit values truncate, so 999.9 reads as 999, not 1000.
		var truncates = false
	}

	let rungs: [Rung]

	func text(for value: Double) -> String {
		let rung = rungs.last { value >= $0.divisor } ?? rungs[0]
		let scaled = rung.truncates ? Double(Int(value / rung.divisor)) : value / rung.divisor
		return String(format: rung.format, scaled)
	}

	static let bitsFull = UnitLadder(rungs: [
		Rung(divisor: 1, format: "%.0f bps"),
		Rung(divisor: 1_000, format: "%.1f Kbps"),
		Rung(divisor: 1_000_000, format: "%.1f Mbps"),
		Rung(divisor: 1_000_000_000, format: "%.2f Gbps"),
	])

	static let bitsCompact = UnitLadder(rungs: [
		Rung(divisor: 1, format: "%.0fb", truncates: true),
		Rung(divisor: 1_000, format: "%.0fK"),
		Rung(divisor: 1_000_000, format: "%.0fM"),
		Rung(divisor: 1_000_000_000, format: "%.1fG"),
	])

	static let bytesFull = UnitLadder(rungs: [
		Rung(divisor: 1, format: "%.0f B/s"),
		Rung(divisor: 1_000, format: "%.1f KB/s"),
		Rung(divisor: 1_000_000, format: "%.1f MB/s"),
		Rung(divisor: 1_000_000_000, format: "%.2f GB/s"),
	])

	static let bytesCompact = UnitLadder(rungs: [
		Rung(divisor: 1, format: "%.0fB", truncates: true),
		Rung(divisor: 1_000, format: "%.0fKB"),
		Rung(divisor: 1_000_000, format: "%.0fMB"),
		Rung(divisor: 1_000_000_000, format: "%.1fGB"),
	])

	static let dataVolume = UnitLadder(rungs: [
		Rung(divisor: 1, format: "%.0f B"),
		Rung(divisor: 1_000, format: "%.1f KB"),
		Rung(divisor: 1_000_000, format: "%.1f MB"),
		Rung(divisor: 1_000_000_000, format: "%.2f GB"),
		Rung(divisor: 1_000_000_000_000, format: "%.2f TB"),
	])
}

/// One place for every throughput string, across unit and format.
enum BandwidthFormatter {
	/// Bytes/sec rendered in `unit` and `style`.
	static func text(bytesPerSecond: Double, unit: BandwidthUnit, style: RateStyle) -> String {
		switch unit {
		case .bits:
			let ladder = style == .full ? UnitLadder.bitsFull : UnitLadder.bitsCompact
			return ladder.text(for: bytesPerSecond * 8)
		case .bytes:
			let ladder = style == .full ? UnitLadder.bytesFull : UnitLadder.bytesCompact
			return ladder.text(for: bytesPerSecond)
		}
	}
}

/// Transferred totals rendered as data volumes; SI prefixes to match rates.
enum DataVolumeFormatter {
	static func text(bytes: UInt64) -> String {
		UnitLadder.dataVolume.text(for: Double(bytes))
	}
}

extension Double {
	/// Full form, bits per second: "12.4 Mbps".
	var bandwidthText: String {
		BandwidthFormatter.text(bytesPerSecond: self, unit: .bits, style: .full)
	}
}

extension UInt64 {
	/// Full data volume: "12.40 GB".
	var dataVolumeText: String {
		DataVolumeFormatter.text(bytes: self)
	}
}
