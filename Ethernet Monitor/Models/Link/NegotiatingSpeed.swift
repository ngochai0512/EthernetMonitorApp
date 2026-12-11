//
//  NegotiatingSpeed.swift
//  Ethernet Monitor
//
//  Negotiated link speed with display text and bit rate.
//

import Foundation

/// `nonisolated`: `MediaInfo` compares these off the main actor, so the members
/// it compares must be usable there too. Raw values are persisted in the
/// network log: never rename them.
nonisolated enum NegotiatingSpeed: String, CaseIterable, Codable {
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

	var compactMenuBarText: String {
		switch self {
		case .tenBaseT:
			return "10M"
		case .hundredBaseTX:
			return "100M"
		case .thousandBaseT:
			return "1G"
		case .twoPointFiveGBaseT:
			return "2.5G"
		case .fiveGBaseT:
			return "5G"
		case .tenGBaseT:
			return "10G"
		case .unknown:
			return "—"
		}
	}

	func menuBarText(style: LinkSpeedStyle) -> String {
		switch style {
		case .full:
			return displayNegotiatingSpeed
		case .compact:
			return compactMenuBarText
		}
	}
}
