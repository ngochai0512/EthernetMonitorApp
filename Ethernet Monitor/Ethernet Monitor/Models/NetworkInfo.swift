//
//  NetworkInfo.swift
//  Ethernet Monitor
//
//  Created by Ngọc Hải on 16/8/26.
//

import Foundation
import SwiftUI

enum Status: String, CaseIterable {
	case connected
	case disconnected
	
	var displayStatus: String {
		switch self {
		case .connected:
			return "Connected"
		case .disconnected:
			return "Disconnected"
		}
	}
	
	var statusColor: Color {
		switch self {
		case .connected:
			return .green
		case .disconnected:
			return .red
		}
	}
	
	var statusSymbol: String {
		switch self {
		case .connected:    
			return "checkmark.circle.fill"
		case .disconnected: 
			return "xmark.circle.fill"
		}
	}
}

enum ConnectionType: CaseIterable {
	case wifi
	case ethernet
	case cellular
	case other
	case disconnected
	
	var displayName: String {
		switch self {
		case .wifi:
			return "Wi-Fi"
		case .ethernet:
			return "Ethernet"
		case .cellular:
			return "Cellular"
		case .other:
			return "Other"
		case .disconnected:
			return "Disconnected"
		}
	}
	
	var typeIcon: String {
		switch self {
		case .wifi:
			return "wifi"
		case .ethernet:
			return "network"
		case .cellular:
			return "cellular"
		case .other: 
			return "questionmark.circle"
		case .disconnected:
			return "network.slash"
		}
	}
	
	var tintColor: Color {
		switch self {
		case .wifi:
			return .blue
		case .ethernet:
			return .teal
		case .cellular:
			return .orange
		case .other:
			return .gray
		case .disconnected:
			return .secondary
		}
	}
}

enum DuplexMode: CaseIterable {
	case full
	case half
	case unknown
	
	var displayDuplexMode: String {
		switch self {
		case .full:
			return "Full-duplex"
		case .half:
			return "Half-duplex"
		case .unknown:
			return "Unknown"
		}
	}
}

enum NegotiatingSpeed: CaseIterable {
	case tenBaseT
	case hundredBaseTX
	case thousandBaseT
	case twoPointFiveGBaseT
	case fiveGBaseT
	case tenGBaseT
	case unknown
	
	var displayNegotiatingSpeed: String {
		switch self {
		case .tenBaseT:
			return "10 Mbps"
		case .hundredBaseTX:
			return "100 Mbps"
		case .thousandBaseT:
			return "1 Gbps"
		case .twoPointFiveGBaseT:
			return "2.5 Gbps"
		case .fiveGBaseT:
			return "5 Gbps"
		case .tenGBaseT:
			return "10 Gbps"
		case .unknown:
			return "Unknown"
		}
	}
	
	var bitsPerSecond: Double {
		switch self {
		case .tenBaseT:
			return 10_000_000
		case .hundredBaseTX:
			return 100_000_000
		case .thousandBaseT:
			return 1_000_000_000
		case .twoPointFiveGBaseT:
			return 2_500_000_000
		case .fiveGBaseT:
			return 5_000_000_000
		case .tenGBaseT:
			return 10_000_000_000
		case .unknown:
			return 0
		}
	}
}

enum MenuBarStyle: String, CaseIterable, Identifiable {
	case bento = "bento"
	case list = "list"
	
	var id: String {rawValue}
	var title: String {self == .bento ? "Bento" : "List"}
}

enum MenuBarMode: String, CaseIterable, Identifiable {
	case icon = "icon"
	case metrics = "metrics"
	var id: String {rawValue}
	var title: String { self == .icon ? "Icon" : "Metrics" }
}

enum RateStyle: String, CaseIterable, Identifiable {
	case full = "full"       // 12.4 Mbps
	case compact = "compact" // 12M    
	var id: String { rawValue }
	var title: String { self == .full ? "Full (12.4 Mbps)" : "Compact (12M)" }
}

struct NetworkInfo {
	var connectionType: ConnectionType
	var isConnected: Status
	
	var ipv4Address: String
	var ipv6Address: String
	
	var gateway: String
	
	var uploadBytes: Double
	var downloadBytes: Double
	
	var duplexMode: DuplexMode
	var negotiatedSpeed: NegotiatingSpeed
}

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
