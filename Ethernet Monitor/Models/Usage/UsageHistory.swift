//
//  UsageHistory.swift
//  Ethernet Monitor
//
//  Persisted day/hour totals plus the all-time rate peaks.
//

import Foundation

nonisolated struct UsageHistory: Codable, Equatable, Sendable {
	var days: [UsageDay]
	var hours: [UsageHour]
	var peak: UsagePeak
	var updatedAt: Date

	init(
		days: [UsageDay] = [],
		hours: [UsageHour] = [],
		peak: UsagePeak = .empty,
		updatedAt: Date = .distantPast
	) {
		self.days = days
		self.hours = hours
		self.peak = peak
		self.updatedAt = updatedAt
	}

	var isEmpty: Bool {
		days.isEmpty && hours.isEmpty
	}

	/// Adds one sample. A nil rate means the interval spanned a sleep or
	/// timeout gap: the bytes are still real, but dividing by that elapsed
	/// time would invent a rate.
	mutating func record(
		downloaded: UInt64,
		uploaded: UInt64,
		downloadRate: Double?,
		uploadRate: Double?,
		at date: Date,
		calendar: Calendar = .current
	) {
		let dayStart = calendar.startOfDay(for: date)
		let dayIndex = dayIndex(for: dayStart)
		days[dayIndex].downloaded += downloaded
		days[dayIndex].uploaded += uploaded
		if let downloadRate {
			days[dayIndex].peakDownload = max(days[dayIndex].peakDownload, downloadRate)
		}
		if let uploadRate {
			days[dayIndex].peakUpload = max(days[dayIndex].peakUpload, uploadRate)
		}

		let hourStart = startOfHour(for: date, calendar: calendar)
		let hourIndex = hourIndex(for: hourStart)
		hours[hourIndex].downloaded += downloaded
		hours[hourIndex].uploaded += uploaded

		if let downloadRate, downloadRate > peak.downloadRate {
			peak.downloadRate = downloadRate
			peak.downloadAt = date
		}
		if let uploadRate, uploadRate > peak.uploadRate {
			peak.uploadRate = uploadRate
			peak.uploadAt = date
		}
		updatedAt = date
	}

	/// Keeps the recap window and the peak-hour window bounded.
	mutating func prune(now: Date, calendar: Calendar = .current) {
		let cutoff = calendar.date(byAdding: .month, value: -12, to: now) ?? now
		let cutoffDay = calendar.startOfDay(for: cutoff)
		days.removeAll { $0.day < cutoffDay }
		hours.removeAll { $0.hour < cutoffDay }
	}

	private mutating func dayIndex(for dayStart: Date) -> Int {
		if let index = days.firstIndex(where: { $0.day == dayStart }) {
			return index
		}
		days.append(UsageDay(day: dayStart))
		days.sort { $0.day < $1.day }
		// The bucket was just appended, so it is always found.
		return days.firstIndex(where: { $0.day == dayStart }) ?? 0
	}

	private mutating func hourIndex(for hourStart: Date) -> Int {
		if let index = hours.firstIndex(where: { $0.hour == hourStart }) {
			return index
		}
		hours.append(UsageHour(hour: hourStart))
		hours.sort { $0.hour < $1.hour }
		// The bucket was just appended, so it is always found.
		return hours.firstIndex(where: { $0.hour == hourStart }) ?? 0
	}

	private func startOfHour(for date: Date, calendar: Calendar) -> Date {
		let components = calendar.dateComponents([.year, .month, .day, .hour], from: date)
		return calendar.date(from: components) ?? date
	}
}
