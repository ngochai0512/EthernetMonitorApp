//
//  MemoryGuard.swift
//  Ethernet Monitor
//
//  Polls the footprint and warns once per launch when the limit is crossed.
//

import Foundation

/// The restart prompt is an opt-in safety valve for long-running menu-bar
/// sessions: sizes are coarse, so the check runs every 30 seconds and can
/// only fire once per launch.
@MainActor
final class MemoryGuard {
	struct Warning: Equatable {
		let usageMB: Double
		let thresholdMB: Int
	}

	static nonisolated let checkInterval: TimeInterval = 30

	private let footprint: MemoryFootprinting
	private let settings: AppSettingsProviding
	private let interval: TimeInterval
	private var timer: Timer?
	private var hasWarned = false

	/// Called once, when usage first crosses the limit.
	var onWarning: ((Warning) -> Void)?

	init(
		footprint: MemoryFootprinting? = nil,
		settings: AppSettingsProviding,
		interval: TimeInterval = MemoryGuard.checkInterval
	) {
		self.footprint = footprint ?? SystemMemoryFootprint()
		self.settings = settings
		self.interval = interval
	}

	deinit {
		timer?.invalidate()
	}

	func start() {
		guard timer == nil else {
			return
		}
		// Check right away so a relaunch with a low limit doesn't sit quietly.
		checkNow()
		let timer = Timer.scheduledTimer(withTimeInterval: interval, repeats: true) { [weak self] _ in
			MainActor.assumeIsolated {
				self?.checkNow()
			}
		}
		timer.tolerance = interval * 0.5
		self.timer = timer
	}

	func stop() {
		timer?.invalidate()
		timer = nil
	}

	/// Internal so tests can drive a check without a timer.
	func checkNow() {
		let threshold = settings.memoryWarningThresholdMB
		guard threshold > 0, !hasWarned else {
			return
		}
		let usage = footprint.footprintMB()
		guard usage >= Double(threshold) else {
			return
		}
		hasWarned = true
		onWarning?(Warning(usageMB: usage, thresholdMB: threshold))
	}
}
