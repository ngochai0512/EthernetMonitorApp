//
//  TrafficState.swift
//  Ethernet Monitor
//
//  Observable live-rate state and the sampling policy that keeps it fed.
//

import Foundation
import Observation

@Observable
@MainActor
final class TrafficState {
	private let throughput: any ThroughputSampling

	@ObservationIgnored private var graphInterval: TimeInterval
	@ObservationIgnored private var menuBarNeedsRates = true
	@ObservationIgnored private var isConnected = false

	/// Observed by the popover so the graph can be built only while visible.
	private(set) var isPopoverVisible = false

	var downloadRate: Double = 0
	var uploadRate: Double = 0

	/// Forwarded, not mirrored: holding a second reference to the sampler's
	/// array would copy-on-write its buffer on every tick. The graph also
	/// reads `downloadRate`, so ticks still invalidate it.
	var rateHistory: [RateSample] {
		get { throughput.rateHistory }
		set { throughput.rateHistory = newValue }
	}

	init(throughput: any ThroughputSampling, interval: TimeInterval) {
		self.throughput = throughput
		self.graphInterval = interval
		// [weak self] avoids a sampler → onUpdate → state retain cycle.
		throughput.onUpdate = { [weak self] in
			guard let self else {
				return
			}
			MainActor.assumeIsolated {
				self.sync()
			}
		}
		sync()
	}

	/// True while the throughput timer is scheduled.
	var isSampling: Bool {
		throughput.isRunning
	}

	/// Rates are sampled only when visible and connected; the rest of the time
	/// the timer (and its syscalls) stays off.
	nonisolated static func shouldSampleRates(wantsRates: Bool, isConnected: Bool) -> Bool {
		wantsRates && isConnected
	}

	func setConnected(_ connected: Bool) {
		isConnected = connected
		applyPolicy()
	}

	/// The menu-bar label shows live rates (metrics mode).
	func setMenuBarNeedsRates(_ needsRates: Bool) {
		menuBarNeedsRates = needsRates
		applyPolicy()
	}

	/// The popover (and its graph) is open.
	func setPopoverVisible(_ visible: Bool) {
		isPopoverVisible = visible
		applyPolicy()
	}

	func setGraphInterval(_ interval: TimeInterval) {
		graphInterval = interval
		applyPolicy()
	}

	/// Called when the link moves to a different interface.
	func setInterface(_ name: String) {
		throughput.setInterface(name)
		throughput.resetRates()
		sync()
	}

	/// Called when the link drops, so stale rates don't linger.
	func resetRates() {
		throughput.resetRates()
		sync()
	}

	/// Test/preview hook: freeze the sampler, optionally dropping the current rates.
	func stopByteCounter(keepRates: Bool = false) {
		throughput.stop(keepRates: keepRates)
		sync()
	}

	private var wantsRates: Bool {
		menuBarNeedsRates || isPopoverVisible
	}

	private func applyPolicy() {
		let shouldSample = Self.shouldSampleRates(
			wantsRates: wantsRates,
			isConnected: isConnected
		)
		if shouldSample {
			throughput.start(interval: graphInterval, resetHistory: false)
		} else {
			throughput.stop(keepRates: true)
		}
	}

	private func sync() {
		downloadRate = throughput.downloadRate
		uploadRate = throughput.uploadRate
	}
}
