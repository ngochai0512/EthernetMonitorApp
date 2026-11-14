//
//  ThroughputMonitor.swift
//  Ethernet Monitor
//
//  Timer-driven live rates over the shared counter reader and estimator.
//

import AppKit
import Foundation

// MARK: - Sampling

/// Sampling surface the facade depends on; tests and previews inject doubles.
@MainActor
protocol ThroughputSampling: AnyObject {
	/// Window mean, so the readout doesn't flicker between ticks.
	var downloadRate: Double { get }
	var uploadRate: Double { get }
	/// Raw per-interval samples, for the graph.
	var rateHistory: [RateSample] { get }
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

	private let byteProvider: InterfaceByteCountProviding
	private var timer: Timer?
	private var config: Configuration
	private var estimator: RateEstimator
	private var smoother: RateSmoother
	private var samples: [RateSample] = []
	private var interfaceName = "-"
	private var wakeObserver: NSObjectProtocol?

	private(set) var downloadRate: Double = 0
	private(set) var uploadRate: Double = 0

	var rateHistory: [RateSample] {
		samples
	}

	/// Fires after each sample so the facade republishes.
	var onUpdate: (() -> Void)?

	init(
		interval: TimeInterval = AppSettingsDefaults.graphInterval,
		byteProvider: InterfaceByteCountProviding? = nil
	) {
		self.config = Configuration(interval: interval)
		self.estimator = RateEstimator(interval: interval)
		self.smoother = RateSmoother(interval: interval)
		self.byteProvider = byteProvider ?? SystemInterfaceByteCountProvider()
		installLifecycleObservers()
	}

	deinit {
		timer?.invalidate()
		if let wakeObserver {
			NSWorkspace.shared.notificationCenter.removeObserver(wakeObserver)
		}
	}

	func setInterface(_ name: String) {
		guard name != interfaceName else {
			return
		}
		interfaceName = name
		resetRates()
	}

	/// Drops the baseline and the displayed rates; history survives.
	func resetRates() {
		estimator.reset()
		smoother.clear()
		downloadRate = 0
		uploadRate = 0
	}

	// MARK: - Timer control

	func start(interval: TimeInterval? = nil, resetHistory: Bool = false) {
		let next = interval ?? config.interval
		if timer != nil, next == config.interval, !resetHistory {
			return
		}
		invalidateTimer()
		config = Configuration(interval: next)
		estimator.interval = next
		// A pause of any length must never be divided by the new interval.
		estimator.reset()
		smoother = RateSmoother(interval: next)
		// The old numbers belong to the paused session, not to this one.
		downloadRate = 0
		uploadRate = 0
		if resetHistory {
			samples.removeAll()
		}
		prime()
		scheduleTimer(next)
	}

	/// True while the sampling timer is scheduled.
	var isRunning: Bool {
		timer != nil
	}

	func stop(keepRates: Bool = false) {
		invalidateTimer()
		estimator.reset()
		if !keepRates {
			smoother.clear()
			downloadRate = 0
			uploadRate = 0
		}
	}

	private func scheduleTimer(_ interval: TimeInterval) {
		// Default mode, as before: live rates don't need to tick while a menu
		// is tracking, and staying out of tracking loops keeps the menu bar
		// interaction untouched.
		let timer = Timer.scheduledTimer(withTimeInterval: interval, repeats: true) { [weak self] _ in
			MainActor.assumeIsolated {
				self?.tick()
			}
		}
		// Let the kernel coalesce this timer with others to cut wakeups.
		timer.tolerance = max(0.02, interval * 0.1)
		self.timer = timer
	}

	private func invalidateTimer() {
		timer?.invalidate()
		timer = nil
	}

	// MARK: - Sampling

	/// Seeds the baseline, so the first visible rate lands one interval later.
	private func prime() {
		guard hasInterface else {
			return
		}
		_ = estimator.consume(byteProvider.counts(for: interfaceName))
	}

	private func tick() {
		guard hasInterface else {
			return
		}
		ingest(byteProvider.counts(for: interfaceName))
	}

	private var hasInterface: Bool {
		interfaceName != "-" && !interfaceName.isEmpty
	}

	/// Internal so tests feed readings without a timer.
	func ingest(_ reading: ByteCounterReading?) {
		guard let result = estimator.consume(reading) else {
			return
		}
		guard case .sample(let delta) = result else {
			return
		}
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

	// MARK: - Lifecycle

	/// The monotonic clock pauses during sleep, so wake-ups re-baseline
	/// instead of reporting the whole nap as one interval.
	private func installLifecycleObservers() {
		wakeObserver = NSWorkspace.shared.notificationCenter.addObserver(
			forName: NSWorkspace.didWakeNotification,
			object: nil,
			queue: .main
		) { [weak self] _ in
			MainActor.assumeIsolated {
				self?.resetRates()
			}
		}
	}
}
