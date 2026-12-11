//
//  ConnectionType.swift
//  Ethernet Monitor
//
//  Active interface kind with display text, icon, and tint.
//

import Foundation
import SwiftUI

/// Raw values are persisted in the network log: never rename them.
nonisolated enum ConnectionType: String, Codable {
	case ethernet
	case cellular
	case other
	case disconnected

	var displayName: String {
		switch self {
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
