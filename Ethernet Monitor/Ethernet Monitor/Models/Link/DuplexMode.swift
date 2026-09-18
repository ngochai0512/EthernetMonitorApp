//
//  DuplexMode.swift
//  Ethernet Monitor
//
//  Ethernet duplex mode with display text.
//

import Foundation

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
