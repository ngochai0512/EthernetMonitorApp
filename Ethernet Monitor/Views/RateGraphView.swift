//
//  RateGraphView.swift
//  Ethernet Monitor
//
//  Download/upload sparklines sharing one Y-domain.
//
//  Created by Ngọc Hải on 11/9/26.
//

import SwiftUI
import Charts

struct RateGraphView: View {
	@Environment(NetworkMonitor.self) private var monitor
	@AppStorage(AppStorageKeys.graphSampleCount) private var sampleCount = AppSettingsDefaults.graphSampleCount

	/// Only the picker's values are honoured; a stale or hand-edited default
	/// falls back instead of asking the chart for a huge array.
	private var sampleLimit: Int {
		switch sampleCount {
		case 60, 120, 240, 600:
			return sampleCount
		default:
			return AppSettingsDefaults.graphSampleCount
		}
	}
	
	var body: some View {
		// Bound the point count so the chart stays cheap at fast intervals.
		let samples = RateHistory.downsampled(monitor.rateHistory, maxPoints: sampleLimit)
		// One shared Y-domain keeps both sparklines comparable.
		let yMax = sharedMax(samples)
		VStack(spacing: 10) {
			sparkline(Strings.cardDownload, samples: samples, keyPath: \.download,
					  tint: .green, current: monitor.downloadRate, symbol: "arrow.down.circle.fill", yMax: yMax)
			sparkline(Strings.cardUpload, samples: samples, keyPath: \.upload,
					  tint: .orange, current: monitor.uploadRate, symbol: "arrow.up.circle.fill", yMax: yMax)
		}
	}

	@ViewBuilder
	private func sparkline(_ title: String, samples: [RateSample], keyPath: KeyPath<RateSample, Double>, tint: Color,
						   current: Double,
						   symbol: String, yMax: Double) -> some View {
		VStack(alignment: .leading, spacing: 4) {
			HStack(spacing: 4) {
				// The glyph and the plotted line share the series tint; the
				// name stays in the label color, which reads at this size.
				Label {
					Text(title)
						.foregroundStyle(.secondary)
				} icon: {
					Image(systemName: symbol)
						.foregroundStyle(tint)
				}
					.font(.caption2.weight(.medium))
				Spacer()
				RateValue(rate: current)
					.font(.caption.bold())
			}
			.accessibilityElement(children: .combine)
			.accessibilityLabel(Strings.rateAccessibilityLabel(title))
			.accessibilityValue(current.bandwidthText)
			
			if samples.count < 2 {
				Text(Strings.sampling)
					.font(.caption2)
					.foregroundStyle(.secondary)
					.frame(maxWidth: .infinity, minHeight: 40, alignment: .center)
			} else {
				Chart(samples) { sample in
					AreaMark(
						x: .value(Strings.chartAxisTime, sample.date),
						y: .value(Strings.chartAxisRate, sample[keyPath: keyPath])
					)
					.foregroundStyle(tint.opacity(0.18))
					.interpolationMethod(.monotone)
					
					LineMark(
						x: .value(Strings.chartAxisTime, sample.date),
						y: .value(Strings.chartAxisRate, sample[keyPath: keyPath])
					)
					.foregroundStyle(tint)
					.interpolationMethod(.monotone)
				}
				.chartXAxis(.hidden)
				.chartYAxis(.hidden)
				.chartYScale(domain: 0...yMax)
				.frame(height: 40)
			}
		}
	}
	
	private func sharedMax(_ samples: [RateSample]) -> Double {
		let peak = samples.map {
			max($0.download, $0.upload)
		}.max() ?? 0
		
		return max(peak, 1_000)
	}
}

#if DEBUG
#Preview("Graph") {
	RateGraphView()
		.environment(PreviewMonitors.connected())
		.frame(width: 320)
		.padding()
}

#Preview("Sampling") {
	RateGraphView()
		.environment(PreviewMonitors.sampling())
		.frame(width: 320)
		.padding()
}
#endif

