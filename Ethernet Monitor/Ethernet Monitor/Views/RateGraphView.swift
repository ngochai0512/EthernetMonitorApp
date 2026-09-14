//
//  RateGraphView.swift
//  Ethernet Monitor
//
//  Created by Ngọc Hải on 11/9/26.
//

import SwiftUI
import Charts

struct RateGraphView: View {
	@Environment(NetworkMonitor.self) private var monitor
	
	var body: some View {
		VStack(spacing: 10) {
			sparkline("Download", samples: monitor.rateHistory, keyPath: \.download,
					  tint: .green, current: monitor.downloadRate, symbol: "arrow.down.circle.fill")
			sparkline("Upload", samples: monitor.rateHistory, keyPath: \.upload,
					  tint: .orange, current: monitor.uploadRate, symbol: "arrow.up.circle.fill")
		}
	//	.onAppear { monitor.startRateRecording() }
	//	.onDisappear { monitor.stopRateRecording() }
	}
	
	@ViewBuilder
	private func sparkline(_ title: String, samples: [RateSample], keyPath: KeyPath<RateSample, Double>, tint: Color,
						   current: Double,
						   symbol: String) -> some View {
		VStack(alignment: .leading, spacing: 4) {
			HStack(spacing: 4) {
				Label(title, systemImage: symbol)
					.font(.caption2.weight(.medium))
					.foregroundStyle(tint)
				Spacer()
				Text(current.bandwidthText)
					.font(.caption.bold().monospacedDigit())
			}
			
			if samples.count < 2 {
				Text("Sampling…")
					.font(.caption2)
					.foregroundStyle(.secondary)
					.frame(maxWidth: .infinity, minHeight: 40, alignment: .center)
			} else {
				Chart(samples) { sample in
					AreaMark(
						x: .value("Time", sample.date),
						y: .value("Rate", sample[keyPath: keyPath])
					)
					.foregroundStyle(tint.opacity(0.18))
					.interpolationMethod(.monotone)
					
					LineMark(
						x: .value("Time", sample.date),
						y: .value("Rate", sample[keyPath: keyPath])
					)
					.foregroundStyle(tint)
					.interpolationMethod(.monotone)
				}
				.chartXAxis(.hidden)
				.chartYAxis(.hidden)
				.chartYScale(domain: 0...sharedMax(samples))
				.frame(height: 40)
			}
		}
	}
	
	private func sharedMax(_ samples: [RateSample]) -> Double {
		let peak = samples.map { max($0.download, $0.upload) }.max() ?? 0
		return max(peak, 1_000)
	}
}

#Preview("Graph") {
	RateGraphView()
		.environment(NetworkMonitor())
		.frame(width: 320)
		.padding()
}

#Preview("Sampling") {
	struct CollectingHolder: View {
		@State private var monitor = NetworkMonitor()
		var body: some View {
			RateGraphView()
				.environment(monitor)
				.frame(width: 320)
				.padding()
				.onAppear {
					// kill live appends first
					monitor.stopByteCounter()
					monitor.stopRateRecording()
					// defer 1 tick so this runs AFTER RateGraphView.onAppear seeds 1 sample
					DispatchQueue.main.async {
						monitor.stopByteCounter()
						monitor.stopRateRecording()
						monitor.rateHistory.removeAll()
					}
				}
		}
	}
	return CollectingHolder()
}

