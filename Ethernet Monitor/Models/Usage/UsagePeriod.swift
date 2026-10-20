//
//  UsagePeriod.swift
//  Ethernet Monitor
//
//  Recap window offered by the Usage pane.
//

import Foundation

nonisolated enum UsagePeriod: String, CaseIterable, Identifiable {
	case month = "1m"
	case quarter = "3m"
	case halfYear = "6m"
	case year = "12m"

	var id: String {
		rawValue
	}

	var months: Int {
		switch self {
		case .month:
			return 1
		case .quarter:
			return 3
		case .halfYear:
			return 6
		case .year:
			return 12
		}
	}

	var title: String {
		switch self {
		case .month:
			return "1M"
		case .quarter:
			return "3M"
		case .halfYear:
			return "6M"
		case .year:
			return "12M"
		}
	}

	/// First day covered by the window, so a partial boundary day is included.
	func startDate(now: Date, calendar: Calendar) -> Date {
		let start = calendar.date(byAdding: .month, value: -months, to: now) ?? now
		return calendar.startOfDay(for: start)
	}
}
