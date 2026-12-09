//
//  ThroughputMonitor.swift
//  Ethernet Monitor
//
//  Live sampling: smoothing and the graph history on top of the sampling engine.
//

import Foundation

// MARK: - Sampling

/// Sampling surface the facade depends on; tests and previews inject doubles.
@MainActor
protocol ThroughputSampling: AnyObject {
	/// Window mean, so the readout doesn't flicker between ticks.
	var downloadRate: Double { get }
	var uploadRate: Double { get }
	/// Raw per-interval samples, for the graph. Settable so previews and
	/// tests can seed the graph without a live sampler.
	var rateHistory: [RateSample] { get set }
	var isRunning: Bool { get }
	var onUpdate: (() -> Void)? { get set }

	func setInterface(_ name: String)
	func resetRates()
	func start(interval: TimeInterval?, resetHistory: Bool)
	func stop(keepRates: Bool)
}

// MARK: - ThroughputMonitor

/// Live sampling: primes a baseline on start, then measures each interval.
@MainActor
final class ThroughputMonitor: ThroughputSampling {
	struct Configuration {
		/// The graph picker offers up to 600 points, so history keeps that many.
		static let sampleCapacity = 600
		var interval: TimeInterval
		var maxSamples: Int {
			Self.sampleCapacity
		}
	}

	private let engine: SamplingEngine
	private var config: Configuration
	private var smoother: RateSmoother
	private var samples: [RateSample] = []

	private(set) var downloadRate: Double = 0
	private(set) var uploadRate: Double = 0

	var rateHistory: [RateSample] {
		get { samples }
		set { samples = newValue }
	}

	/// Fires after each sample so the facade republishes.
	var onUpdate: (() -> Void)?

	init(
		interval: TimeInterval = AppSettingsDefaults.graphInterval,
		byteProvider: InterfaceByteCountProviding? = nil
	) {
		self.config = Configuration(interval: interval)
		self.smoother = RateSmoother(interval: interval)
		self.engine = SamplingEngine(byteProvider: byteProvider, interval: interval)

		engine.onDelta = { [weak self] delta in
			MainActor.assumeIsolated {
				self?.record(delta)
			}
		}
		engine.onWake = { [weak self] in
			MainActor.assumeIsolated {
				self?.resetRates()
			}
		}
	}

	func setInterface(_ name: String) {
		guard engine.setInterface(name) else {
			return
		}
		resetRates()
	}

	/// Drops the baseline and the displayed rates; history survives.
	func resetRates() {
		engine.resetBaseline()
		smoother.clear()
		downloadRate = 0
		uploadRate = 0
	}

	// MARK: - Timer control

	func start(interval: TimeInterval? = nil, resetHistory: Bool = false) {
		let next = interval ?? config.interval
		if engine.isRunning, next == config.interval, !resetHistory {
			return
		}
		config = Configuration(interval: next)
		smoother = RateSmoother(interval: next)
		// The old numbers belong to the paused session, not to this one.
		downloadRate = 0
		uploadRate = 0
		if resetHistory {
			samples.removeAll()
		}
		engine.start(interval: next, toleranceFloor: 0.02)
	}

	/// True while the sampling timer is scheduled.
	var isRunning: Bool {
		engine.isRunning
	}

	func stop(keepRates: Bool = false) {
		engine.stop()
		engine.resetBaseline()
		if !keepRates {
			smoother.clear()
			downloadRate = 0
			uploadRate = 0
		}
	}

	// MARK: - Sampling

	/// Internal so tests feed readings without a timer.
	func ingest(_ reading: ByteCounterReading?) {
		engine.feed(reading)
	}

	private func record(_ delta: CounterDelta) {
		guard let download = delta.downloadRate, let upload = delta.uploadRate else {
			// A stall or a sleep: the bytes are real, the rate would be fiction.
			return
		}

		smoother.add(download: download, upload: upload, at: delta.date)
		let display = smoother.display(at: delta.date)
		downloadRate = display.download
		uploadRate = display.upload

		samples.append(RateSample(date: delta.date, download: download, upload: upload))
		if samples.count > config.maxSamples {
			samples.removeFirst()
		}
		onUpdate?()
	}
}
