//
//  MenuPreferences.swift
//  Ethernet Monitor
//
//  Menu-bar presentation choices: layout, label mode, and rate format.
//

import Foundation

enum MenuBarStyle: String, CaseIterable, Identifiable {
	case bento = "bento"
	case list = "list"

	var id: String { rawValue }
	var title: String {
		self == .bento ? "Bento" : "List"
	}
}

enum MenuBarMode: String, CaseIterable, Identifiable {
	case icon = "icon"
	case metrics = "metrics"
	
	var id: String { rawValue }
	var title: String {
		self == .icon ? "Icon" : "Metrics"
	}
}

enum RateStyle: String, CaseIterable, Identifiable {
	case full = "full"       // 12.4 Mbps
	case compact = "compact" // 12M
	
	var id: String { rawValue }
	var title: String {
		self == .full ? "Full (12.4 Mbps)" : "Compact (12M)"
	}
}
