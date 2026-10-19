//
//  UsageHistoryTests.swift
//  Ethernet MonitorTests
//
//  Bucketing, peaks, retention, aggregation, and file round-trips.
//

import Foundation
import Testing
@testable import Ethernet_Monitor

@Suite("UsageHistory")
@MainActor
struct UsageHistoryTests {
	private var calendar: Calendar {
		var calendar = Calendar(identifier: .gregorian)
		calendar.timeZone = TimeZone(secondsFromGMT: 0)!
		return calendar
	}

	private func makeDate(_ year: Int, _ month: Int, _ day: Int, _ hour: Int, _ minute: Int = 0) -> Date {
		calendar.date(
			from: DateComponents(year: year, month: month, day: day, hour: hour, minute: minute)
		)!
	}

	// MARK: - Bucketing

	@Test func recordSumsSamplesOnTheSameDay() {
		var history = UsageHistory()
		history.record(
			downloaded: 100,
			uploaded: 10,
			downloadRate: 10,
			uploadRate: 1,
			at: makeDate(2026, 10, 19, 9),
			calendar: calendar
		)
		history.record(
			downloaded: 200,
			uploaded: 20,
			downloadRate: 20,
			uploadRate: 2,
			at: makeDate(2026, 10, 19, 18),
			calendar: calendar
		)

		#expect(history.days.count == 1)
		#expect(history.days[0].downloaded == 300)
		#expect(history.days[0].uploaded == 30)
		#expect(history.hours.count == 2)
	}

	@Test func recordStartsANewDayAtMidnight() {
		var history = UsageHistory()
		history.record(
			downloaded: 100,
			uploaded: 0,
			downloadRate: nil,
			uploadRate: nil,
			at: makeDate(2026, 10, 19, 23, 59),
			calendar: calendar
		)
		history.record(
			downloaded: 200,
			uploaded: 0,
			downloadRate: nil,
			uploadRate: nil,
			at: makeDate(2026, 10, 20, 0, 1),
			calendar: calendar
		)

		#expect(history.days.count == 2)
		#expect(history.days[0].day == calendar.startOfDay(for: makeDate(2026, 10, 19, 12)))
		#expect(history.days[0].downloaded == 100)
		#expect(history.days[1].downloaded == 200)
	}

	@Test func recordSumsSamplesInTheSameHour() {
		var history = UsageHistory()
		history.record(
			downloaded: 10,
			uploaded: 0,
			downloadRate: nil,
			uploadRate: nil,
			at: makeDate(2026, 10, 19, 10, 1),
			calendar: calendar
		)
		history.record(
			downloaded: 20,
			uploaded: 0,
			downloadRate: nil,
			uploadRate: nil,
			at: makeDate(2026, 10, 19, 10, 59),
			calendar: calendar
		)

		#expect(history.hours.count == 1)
		#expect(history.hours[0].downloaded == 30)
	}

	// MARK: - Peaks

	@Test func peakKeepsTheFastestSample() {
		var history = UsageHistory()
		let first = makeDate(2026, 10, 19, 9)
		let second = makeDate(2026, 10, 19, 10)
		let third = makeDate(2026, 10, 19, 11)
		history.record(downloaded: 1, uploaded: 1, downloadRate: 100, uploadRate: 10, at: first, calendar: calendar)
		history.record(downloaded: 1, uploaded: 1, downloadRate: 300, uploadRate: 30, at: second, calendar: calendar)
		history.record(downloaded: 1, uploaded: 1, downloadRate: 200, uploadRate: 20, at: third, calendar: calendar)

		#expect(history.peak.downloadRate == 300)
		#expect(history.peak.downloadAt == second)
		#expect(history.peak.uploadRate == 30)
		#expect(history.days[0].peakDownload == 300)
		#expect(history.days[0].peakUpload == 30)
	}

	@Test func nilRateStillCountsVolume() {
		var history = UsageHistory()
		history.record(
			downloaded: 5,
			uploaded: 7,
			downloadRate: nil,
			uploadRate: nil,
			at: makeDate(2026, 10, 19, 9),
			calendar: calendar
		)

		#expect(history.days[0].total == 12)
		#expect(!history.peak.hasValues)
	}

	// MARK: - Retention

	@Test func pruneDropsBucketsOlderThanAYear() {
		var history = UsageHistory()
		history.record(
			downloaded: 1,
			uploaded: 0,
			downloadRate: nil,
			uploadRate: nil,
			at: makeDate(2025, 9, 1, 12),
			calendar: calendar
		)
		history.record(
			downloaded: 2,
			uploaded: 0,
			downloadRate: nil,
			uploadRate: nil,
			at: makeDate(2026, 1, 10, 12),
			calendar: calendar
		)
		history.prune(now: makeDate(2026, 10, 19, 12), calendar: calendar)

		#expect(history.days.count == 1)
		#expect(history.days[0].downloaded == 2)
		#expect(history.hours.count == 1)
	}

	// MARK: - Statistics

	@Test func mostActiveDayIgnoresToday() {
		let now = makeDate(2026, 10, 19, 12)
		let today = calendar.startOfDay(for: now)
		let yesterday = calendar.date(byAdding: .day, value: -1, to: today)!
		let days = [
			UsageDay(day: yesterday, downloaded: 100, uploaded: 20),
			UsageDay(day: today, downloaded: 10_000, uploaded: 0)
		]

		let mostActive = UsageStatistics.mostActiveDay(days, now: now, calendar: calendar)
		#expect(mostActive?.day == yesterday)
	}

	@Test func busiestHourAggregatesByHourOfDay() {
		let hours = [
			UsageHour(hour: makeDate(2026, 10, 18, 9), downloaded: 100),
			UsageHour(hour: makeDate(2026, 10, 19, 9), downloaded: 200),
			UsageHour(hour: makeDate(2026, 10, 18, 18), downloaded: 250)
		]

		let busiest = UsageStatistics.busiestHour(hours, calendar: calendar)
		#expect(busiest?.hour == 9)
		#expect(busiest?.total == 300)
	}

	@Test func totalsSumBothDirections() {
		let days = [
			UsageDay(day: makeDate(2026, 10, 18, 12), downloaded: 100, uploaded: 10),
			UsageDay(day: makeDate(2026, 10, 19, 12), downloaded: 200, uploaded: 20)
		]

		#expect(UsageStatistics.totalDownloaded(days) == 300)
		#expect(UsageStatistics.totalUploaded(days) == 30)
	}

	@Test func periodFilteringRespectsTheWindow() {
		let now = makeDate(2026, 10, 19, 12)
		var history = UsageHistory()
		history.record(
			downloaded: 10,
			uploaded: 0,
			downloadRate: nil,
			uploadRate: nil,
			at: calendar.date(byAdding: .day, value: -10, to: now)!,
			calendar: calendar
		)
		history.record(
			downloaded: 20,
			uploaded: 0,
			downloadRate: nil,
			uploadRate: nil,
			at: calendar.date(byAdding: .month, value: -2, to: now)!,
			calendar: calendar
		)

		let month = UsageStatistics.days(from: history, period: .month, now: now, calendar: calendar)
		let year = UsageStatistics.days(from: history, period: .year, now: now, calendar: calendar)
		#expect(month.count == 1)
		#expect(year.count == 2)
	}

	// MARK: - Persistence

	@Test func codableRoundTrip() throws {
		var history = UsageHistory()
		history.record(
			downloaded: 1234,
			uploaded: 5678,
			downloadRate: 99,
			uploadRate: 88,
			at: makeDate(2026, 10, 19, 8),
			calendar: calendar
		)

		let encoder = JSONEncoder()
		encoder.dateEncodingStrategy = .secondsSince1970
		let decoder = JSONDecoder()
		decoder.dateDecodingStrategy = .secondsSince1970
		let decoded = try decoder.decode(UsageHistory.self, from: encoder.encode(history))

		#expect(decoded == history)
	}

	@Test func fileStoreRoundTrips() async {
		let directory = FileManager.default.temporaryDirectory
			.appendingPathComponent("usage-\(UUID().uuidString)", isDirectory: true)
		defer {
			// Best-effort cleanup; a leftover temp directory is harmless.
			try? FileManager.default.removeItem(at: directory)
		}
		let store = FileUsageHistoryStore(fileURL: directory.appendingPathComponent("history.json"))
		var history = UsageHistory()
		history.record(
			downloaded: 1234,
			uploaded: 5678,
			downloadRate: 99,
			uploadRate: 88,
			at: makeDate(2026, 10, 19, 8),
			calendar: calendar
		)

		await store.save(history)
		let loaded = await store.load()
		#expect(loaded == history)
	}

	@Test func missingFileLoadsAnEmptyRecap() async {
		let url = FileManager.default.temporaryDirectory
			.appendingPathComponent("usage-missing-\(UUID().uuidString).json")
		let store = FileUsageHistoryStore(fileURL: url)

		let loaded = await store.load()
		#expect(loaded.isEmpty)
	}
}
