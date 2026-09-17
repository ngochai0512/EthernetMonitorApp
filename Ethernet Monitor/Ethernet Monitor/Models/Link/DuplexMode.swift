//
//  DuplexMode.swift
//  Ethernet Monitor
//
//  Moved from NetworkInfo.swift — no behavior change.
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
