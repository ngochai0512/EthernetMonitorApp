//
//  UsagePane.swift
//  Ethernet Monitor
//
//  Reflect-style recap of transferred volume, speed, and highlights.
//

import SwiftUI
import Charts

/// Which direction the headline chart emphasizes; the other direction renders dotted.
private enum UsageChartMetric: String, CaseIterable, Identifiable {
	case downloaded
	case uploaded

	var id: String {
		rawValue
	}

	var title: String {
		switch self {
		case .downloaded:
			return "Downloaded"
		case .uploaded:
			return "Uploaded"
		}
	}
}

/// One calendar day with zero-filled totals so the curve stays continuous.
private struct UsageChartPoint: Identifiable {
	let date: Date
	let downloaded: Double
	let uploaded: Double

	var id: Date {
		date
	}
}

struct UsagePane: View {
	@Environment(NetworkMonitor.self) private var monitor
	@AppStorage(AppStorageKeys.trackUsageHistory) private var trackUsageHistory = true
	@AppStorage(AppStorageKeys.usageInterval) private var usageInterval = UsageRecorder.defaultInterval
	@AppStorage(AppStorageKeys.usagePeriod) private var periodRaw = UsagePeriod.month.rawValue
	@State private var metric: UsageChartMetric = .downloaded
	@State private var confirmClear = false

	private var period: UsagePeriod {
		UsagePeriod(rawValue: periodRaw) ?? .month
	}

	private var days: [UsageDay] {
		UsageStatistics.days(from: monitor.usageHistory, period: period)
	}

	private var hours: [UsageHour] {
		UsageStatistics.hours(from: monitor.usageHistory, period: period)
	}

	private var totalDownloaded: UInt64 {
		UsageStatistics.totalDownloaded(days)
	}

	private var totalUploaded: UInt64 {
		UsageStatistics.totalUploaded(days)
	}

	private var totalData: UInt64 {
		totalDownloaded + totalUploaded
	}

	private var mostActiveDay: UsageDay? {
		UsageStatistics.mostActiveDay(days)
	}

	private var busiestHour: UsageHourHighlight? {
		UsageStatistics.busiestHour(hours)
	}

	/// Every day in the window, zero-filled so gaps read as flat rather than missing.
	private var chartPoints: [UsageChartPoint] {
		let calendar = Calendar.current
		let now = Date()
		var cursor = period.startDate(now: now, calendar: calendar)
		let end = calendar.startOfDay(for: now)
		var points: [UsageChartPoint] = []
		var guardCount = 0
		while cursor <= end, guardCount < 400 {
			let match = days.first { calendar.isDate($0.day, inSameDayAs: cursor) }
			points.append(
				UsageChartPoint(
					date: cursor,
					downloaded: Double(match?.downloaded ?? 0),
					uploaded: Double(match?.uploaded ?? 0)
				)
			)
			guard let next = calendar.date(byAdding: .day, value: 1, to: cursor) else {
				break
			}
			cursor = next
			guardCount += 1
		}
		return points
	}

	var body: some View {
		Form {
			if monitor.usageHistory.isEmpty {
				Section {
					periodPicker
				}
				Section {
					if trackUsageHistory {
						ContentUnavailableView {
							Label("Collecting data", systemImage: "chart.bar.xaxis")
						} description: {
							Text("Totals, peaks, and graphs appear after the first samples. Only traffic while Ethernet Monitor is running is counted.")
						}
						.frame(maxWidth: .infinity, minHeight: 180)
					} else {
						ContentUnavailableView {
							Label("Tracking is off", systemImage: "pause.circle")
						} description: {
							Text("Turn on Track usage history below to start collecting totals and peaks.")
						}
						.frame(maxWidth: .infinity, minHeight: 180)
					}
				}
			} else {
				Section {
					headlineStats
				}
				Section {
					periodPicker
					chartHeader
					Divider()
					usageChart
					peaksFootnote
				}
			}

			Section("Tracking") {
				trackingControls
			}
		}
		.formStyle(.grouped)
		.navigationTitle("Usage")
		.confirmationDialog(
			"Clear usage history?",
			isPresented: $confirmClear
		) {
			Button("Clear history", role: .destructive) {
				monitor.clearUsageHistory()
			}
			Button("Cancel", role: .cancel) {}
		} message: {
			Text("This deletes every recorded total and peak. It can't be undone.")
		}
	}

	// MARK: - Headlines

	private var periodPicker: some View {
		Picker("Period", selection: $periodRaw) {
			ForEach(UsagePeriod.allCases) { candidate in
				Text(candidate.title).tag(candidate.rawValue)
			}
		}
		.pickerStyle(.segmented)
	}

	private var headlineStats: some View {
		HStack(alignment: .top, spacing: 36) {
			headline(value: weekdayText, label: "MOST ACTIVE DAY")
			headline(value: peakHourText, label: "PEAK HOUR")
			headline(value: totalData.dataVolumeText, label: "TOTAL DATA")
		}
		.padding(.vertical, 4)
	}

	private func headline(value: String, label: String) -> some View {
		VStack(alignment: .leading, spacing: 4) {
			Text(value)
				.font(.largeTitle)
				.lineLimit(1)
				.minimumScaleFactor(0.7)
			Text(label)
				.font(.caption)
				.foregroundStyle(.secondary)
				.tracking(1.2)
		}
	}

	private var weekdayText: String {
		guard let mostActiveDay else {
			return "—"
		}
		return mostActiveDay.day.formatted(.dateTime.weekday(.wide))
	}

	private var peakHourText: String {
		guard let busiestHour else {
			return "—"
		}
		var components = DateComponents()
		components.hour = busiestHour.hour
		let date = Calendar.current.date(from: components) ?? Date()
		return date.formatted(.dateTime.hour(.defaultDigits(amPM: .abbreviated)))
	}

	// MARK: - Chart

	private var chartHeader: some View {
		HStack {
			Text("YOUR DATA USAGE")
				.font(.caption)
				.foregroundStyle(.secondary)
				.tracking(1.2)
			Spacer()
			Picker("", selection: $metric) {
				ForEach(UsageChartMetric.allCases) { candidate in
					Text(candidate.title).tag(candidate)
				}
			}
			.pickerStyle(.segmented)
			.labelsHidden()
			.frame(maxWidth: 260)
		}
	}

	private func value(for point: UsageChartPoint, metric: UsageChartMetric) -> Double {
		switch metric {
		case .downloaded:
			return point.downloaded
		case .uploaded:
			return point.uploaded
		}
	}

	private var otherMetric: UsageChartMetric {
		metric == .downloaded ? .uploaded : .downloaded
	}

	private var usageChart: some View {
		Chart(chartPoints) { point in
			LineMark(
				x: .value("Day", point.date, unit: .day),
				y: .value("Volume", value(for: point, metric: metric))
			)
			.foregroundStyle(Color.orange)
			.lineStyle(StrokeStyle(lineWidth: 2.5))
			.interpolationMethod(.catmullRom)

			LineMark(
				x: .value("Day", point.date, unit: .day),
				y: .value("Volume", value(for: point, metric: otherMetric))
			)
			.foregroundStyle(Color.orange.opacity(0.65))
			.lineStyle(StrokeStyle(lineWidth: 2, lineCap: .round, dash: [1, 5]))
			.interpolationMethod(.catmullRom)
		}
		.chartXAxis {
			AxisMarks(values: .automatic(desiredCount: 5)) { _ in
				AxisValueLabel(format: .dateTime.month(.abbreviated).day().year())
			}
		}
		.chartYAxis {
			AxisMarks(position: .leading) { value in
				AxisGridLine(stroke: StrokeStyle(lineWidth: 0.5, dash: [4, 4]))
				AxisValueLabel {
					if let bytes = value.as(Double.self) {
						Text(UInt64(max(bytes, 0)).dataVolumeText)
					}
				}
			}
		}
		.frame(height: 220)
		.accessibilityElement(children: .ignore)
		.accessibilityLabel("Data usage by day")
		.accessibilityValue("Downloaded \(totalDownloaded.dataVolumeText), uploaded \(totalUploaded.dataVolumeText).")
	}

	private var peaksFootnote: some View {
		VStack(alignment: .leading, spacing: 2) {
			if let at = monitor.usageHistory.peak.downloadAt {
				Text("Peak download \(monitor.usageHistory.peak.downloadRate.bandwidthText) · \(at.formatted(.dateTime.month(.abbreviated).day().hour().minute()))")
			}
			if let at = monitor.usageHistory.peak.uploadAt {
				Text("Peak upload \(monitor.usageHistory.peak.uploadRate.bandwidthText) · \(at.formatted(.dateTime.month(.abbreviated).day().hour().minute()))")
			}
		}
		.font(.caption)
		.foregroundStyle(.secondary)
	}

	// MARK: - Tracking

	private var trackingControls: some View {
		VStack(alignment: .leading, spacing: 10) {
			Toggle(isOn: $trackUsageHistory) {
				VStack(alignment: .leading, spacing: 2) {
					Text("Track usage history")
					Text("Records totals and peak rates in the background. Data stays on this Mac.")
						.font(.caption)
						.foregroundStyle(.secondary)
				}
			}
			.toggleStyle(.switch)
			.onChange(of: trackUsageHistory) { _, _ in
				monitor.usageTrackingSettingChanged()
			}

			Picker("Sample every", selection: $usageInterval) {
				Text("30 seconds").tag(30.0)
				Text("1 minute").tag(60.0)
				Text("2 minutes").tag(120.0)
			}
			.disabled(!trackUsageHistory)
			.onChange(of: usageInterval) { _, _ in
				monitor.usageTrackingSettingChanged()
			}

			Text("Only traffic while Ethernet Monitor is running is counted. Faster sampling catches shorter peaks but wakes the CPU more often.")
				.font(.caption)
				.foregroundStyle(.secondary)

			Button("Clear usage history", role: .destructive) {
				confirmClear = true
			}
			.disabled(monitor.usageHistory.isEmpty)
		}
		.padding(.vertical, 4)
	}
}

#if DEBUG
#Preview {
	UsagePane()
		.environment(PreviewMonitors.connected())
		.frame(width: 640, height: 560)
}
#endif
