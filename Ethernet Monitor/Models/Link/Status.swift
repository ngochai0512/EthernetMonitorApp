//
//  Status.swift
//  Ethernet Monitor
//
//  Link status with display text, tint, and SF Symbol.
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
