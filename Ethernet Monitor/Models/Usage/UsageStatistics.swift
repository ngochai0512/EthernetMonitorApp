//
//  UsageStatistics.swift
//  Ethernet Monitor
//
//  Aggregations behind the Usage pane's highlights and charts.
//

import Foundation

nonisolated struct UsageHourHighlight: Equatable, Sendable {
	let hour: Int // 0...23, local time
	let downloaded: UInt64
	let uploaded: UInt64

	var total: UInt64 {
		downloaded + uploaded
	}
}

nonisolated enum UsageStatistics {
	// MARK: - Period filtering

	static func days(
		from history: UsageHistory,
		period: UsagePeriod,
		now: Date = .now,
		calendar: Calendar = .current
	) -> [UsageDay] {
		let start = period.startDate(now: now, calendar: calendar)
		return history.days.filter { $0.day >= start }
	}

	static func hours(
		from history: UsageHistory,
		period: UsagePeriod,
		now: Date = .now,
		calendar: Calendar = .current
	) -> [UsageHour] {
		let start = period.startDate(now: now, calendar: calendar)
		return history.hours.filter { $0.hour >= start }
	}

	// MARK: - Totals

	static func totalDownloaded(_ days: [UsageDay]) -> UInt64 {
		days.reduce(0) { $0 + $1.downloaded }
	}

	static func totalUploaded(_ days: [UsageDay]) -> UInt64 {
		days.reduce(0) { $0 + $1.uploaded }
	}

	// MARK: - Highlights

	/// Highest combined volume among completed days; today is still partial,
	/// so it cannot win the recap.
	static func mostActiveDay(
		_ days: [UsageDay],
		now: Date = .now,
		calendar: Calendar = .current
	) -> UsageDay? {
		let today = calendar.startOfDay(for: now)
		return days
			.filter { $0.day < today }
			.max { $0.total < $1.total }
	}

	/// Busiest hour of the day across the window, matching Reflect's
	/// "peak activity time" rather than a single busiest hour bucket.
	static func busiestHour(
		_ hours: [UsageHour],
		calendar: Calendar = .current
	) -> UsageHourHighlight? {
		var downloaded = [UInt64](repeating: 0, count: 24)
		var uploaded = [UInt64](repeating: 0, count: 24)
		for hour in hours {
			let component = calendar.component(.hour, from: hour.hour)
			guard (0..<24).contains(component) else {
				continue
			}
			downloaded[component] += hour.downloaded
			uploaded[component] += hour.uploaded
		}

		let totals = (0..<24).map { downloaded[$0] + uploaded[$0] }
		guard let busiest = totals.max(), busiest > 0 else {
			return nil
		}
		guard let index = totals.firstIndex(of: busiest) else {
			return nil
		}
		return UsageHourHighlight(
			hour: index,
			downloaded: downloaded[index],
			uploaded: uploaded[index]
		)
	}
}
