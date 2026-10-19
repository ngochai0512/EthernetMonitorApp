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

/// One place for every throughput string, across unit and format.
enum BandwidthFormatter {
	/// Bytes/sec rendered in `unit` and `style`.
	static func text(bytesPerSecond: Double, unit: BandwidthUnit, style: RateStyle) -> String {
		switch unit {
		case .bits:
			return bitsText(bitsPerSecond: bytesPerSecond * 8, style: style)
		case .bytes:
			return bytesText(bytesPerSecond: bytesPerSecond, style: style)
		}
	}

	private static func bitsText(bitsPerSecond bps: Double, style: RateStyle) -> String {
		switch style {
		case .full:
			switch bps {
			case ..<1_000:
				return String(format: "%.0f bps", bps)
			case ..<1_000_000:
				return String(format: "%.1f Kbps", bps / 1_000)
			case ..<1_000_000_000:
				return String(format: "%.1f Mbps", bps / 1_000_000)
			default:
				return String(format: "%.2f Gbps", bps / 1_000_000_000)
			}
		case .compact:
			switch bps {
			case ..<1_000:
				return "\(Int(bps))b"
			case ..<1_000_000:
				return String(format: "%.0fK", bps / 1_000)
			case ..<1_000_000_000:
				return String(format: "%.0fM", bps / 1_000_000)
			default:
				return String(format: "%.1fG", bps / 1_000_000_000)
			}
		}
	}

	private static func bytesText(bytesPerSecond bs: Double, style: RateStyle) -> String {
		switch style {
		case .full:
			switch bs {
			case ..<1_000:
				return String(format: "%.0f B/s", bs)
			case ..<1_000_000:
				return String(format: "%.1f KB/s", bs / 1_000)
			case ..<1_000_000_000:
				return String(format: "%.1f MB/s", bs / 1_000_000)
			default:
				return String(format: "%.2f GB/s", bs / 1_000_000_000)
			}
		case .compact:
			switch bs {
			case ..<1_000:
				return "\(Int(bs))B"
			case ..<1_000_000:
				return String(format: "%.0fKB", bs / 1_000)
			case ..<1_000_000_000:
				return String(format: "%.0fMB", bs / 1_000_000)
			default:
				return String(format: "%.1fGB", bs / 1_000_000_000)
			}
		}
	}
}

/// Transferred totals rendered as data volumes; SI prefixes to match rates.
enum DataVolumeFormatter {
	static func text(bytes: UInt64) -> String {
		let value = Double(bytes)
		switch value {
		case ..<1_000:
			return String(format: "%.0f B", value)
		case ..<1_000_000:
			return String(format: "%.1f KB", value / 1_000)
		case ..<1_000_000_000:
			return String(format: "%.1f MB", value / 1_000_000)
		case ..<1_000_000_000_000:
			return String(format: "%.2f GB", value / 1_000_000_000)
		default:
			return String(format: "%.2f TB", value / 1_000_000_000_000)
		}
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
