//
//  ConnectionType.swift
//  Ethernet Monitor
//
//  Active interface kind with display text, icon, and tint.
//

import Foundation
import SwiftUI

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
