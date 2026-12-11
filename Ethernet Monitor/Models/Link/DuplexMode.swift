//
//  DuplexMode.swift
//  Ethernet Monitor
//
//  Ethernet duplex mode with display text.
//

import Foundation

/// `nonisolated`: `MediaInfo` compares these off the main actor, so the members
/// it compares must be usable there too. Raw values are persisted in the
/// network log: never rename them.
nonisolated enum DuplexMode: String, CaseIterable, Codable {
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
