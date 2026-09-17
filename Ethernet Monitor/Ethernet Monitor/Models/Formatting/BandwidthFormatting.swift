//
//  BandwidthFormatting.swift
//  Ethernet Monitor
//
//  Moved from Models/NetworkInfo.swift — Double formatters only, no behavior change.
//

import Foundation

// live number update in menu bar
extension Double {
	///  "12.4 Mbps"
	var bandwidthText: String {
		let bps = self * 8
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
	}
	/// Compact form for the menu bar: "↓12M"
	var compactBandwidthText: String {
		let bps = self * 8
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
