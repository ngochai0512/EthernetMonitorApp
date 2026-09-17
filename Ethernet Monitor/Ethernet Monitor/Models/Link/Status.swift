//
//  Status.swift
//  Ethernet Monitor
//
//  Moved from NetworkInfo.swift — no behavior change.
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
