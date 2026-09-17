//
//  MenuPreferences.swift
//  Ethernet Monitor
//
//  Moved from Models/NetworkInfo.swift — menu/UI prefs only, no behavior change.
//

import Foundation

enum MenuBarStyle: String, CaseIterable, Identifiable {
	case bento = "bento"
	case list = "list"

	var id: String { rawValue }
	var title: String { self == .bento ? "Bento" : "List" }
}

enum MenuBarMode: String, CaseIterable, Identifiable {
	case icon = "icon"
	case metrics = "metrics"
	var id: String { rawValue }
	var title: String { self == .icon ? "Icon" : "Metrics" }
}

enum RateStyle: String, CaseIterable, Identifiable {
	case full = "full"       // 12.4 Mbps
	case compact = "compact" // 12M
	var id: String { rawValue }
	var title: String { self == .full ? "Full (12.4 Mbps)" : "Compact (12M)" }
}
