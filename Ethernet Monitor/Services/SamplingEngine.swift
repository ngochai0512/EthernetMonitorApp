//
//  SamplingEngine.swift
//  Ethernet Monitor
//
//  Interface, baseline, and timer shared by the live and usage samplers.
//

import AppKit
import Foundation

/// Samples one interface's counters: which interface, the last reading, and
/// the repeating timer. Callers only decide what a delta means.
@MainActor
final class SamplingEngine {
	private let byteProvider: InterfaceByteCountProviding
	private var estimator: RateEstimator
	private var timer: Timer?
	private var wakeObserver: NSObjectProtocol?

	private(set) var interfaceName = "-"

	/// Fires once per usable interval; a stall still arrives with nil rates.
	var onDelta: ((CounterDelta) -> Void)?
	/// Fires on wake, after the baseline is dropped.
	var onWake: (() -> Void)?

	init(byteProvider: InterfaceByteCountProviding? = nil, interval: TimeInterval) {
		self.byteProvider = byteProvider ?? SystemInterfaceByteCountProvider()
		self.estimator = RateEstimator(interval: interval)
		installWakeObserver()
	}

	deinit {
		timer?.invalidate()
		if let wakeObserver {
			NSWorkspace.shared.notificationCenter.removeObserver(wakeObserver)
		}
	}

	var isRunning: Bool {
		timer != nil
	}

	/// True when the engine actually moved to a new interface.
	@discardableResult
	func setInterface(_ name: String) -> Bool {
		guard name != interfaceName else {
			return false
		}
		interfaceName = name
		estimator.reset()
		return true
	}

	// MARK: - Timer

	/// Starts a fresh cycle: the old baseline can't be divided by the new
	/// interval, and the first read only seeds the next one.
	func start(interval: TimeInterval, toleranceFloor: TimeInterval) {
		stopTimer()
		estimator.interval = interval
		estimator.reset()
		prime()
		let timer = Timer.scheduledTimer(withTimeInterval: interval, repeats: true) { [weak self] _ in
			MainActor.assumeIsolated {
				self?.read()
			}
		}
		// Let the kernel coalesce this timer with others to cut wakeups.
		timer.tolerance = max(toleranceFloor, interval * 0.1)
		self.timer = timer
	}

	/// Stops the timer; the caller decides whether the baseline survives.
	func stop() {
		stopTimer()
	}

	/// Drops the baseline without touching the timer.
	func resetBaseline() {
		estimator.reset()
	}

	private func stopTimer() {
		timer?.invalidate()
		timer = nil
	}

	// MARK: - Sampling

	/// Seeds the baseline, so the first visible rate lands one interval later.
	func prime() {
		guard hasInterface else {
			return
		}
		_ = estimator.consume(byteProvider.counts(for: interfaceName))
	}

	/// Reads the interface once and reports the delta, if there is one.
	func read() {
		guard hasInterface else {
			return
		}
		feed(byteProvider.counts(for: interfaceName))
	}

	/// Feeds a caller-supplied reading; tests drive the math without a provider.
	func feed(_ reading: ByteCounterReading?) {
		guard let result = estimator.consume(reading) else {
			return
		}
		guard case .sample(let delta) = result else {
			return
		}
		onDelta?(delta)
	}

	private var hasInterface: Bool {
		!interfaceName.isEmpty && interfaceName != "-"
	}

	// MARK: - Lifecycle

	/// The monotonic clock pauses during sleep, so wake-ups drop the baseline
	/// instead of charging the whole nap to one interval.
	private func installWakeObserver() {
		wakeObserver = NSWorkspace.shared.notificationCenter.addObserver(
			forName: NSWorkspace.didWakeNotification,
			object: nil,
			queue: .main
		) { [weak self] _ in
			MainActor.assumeIsolated {
				guard let self else {
					return
				}
				self.estimator.reset()
				self.onWake?()
			}
		}
	}
}
