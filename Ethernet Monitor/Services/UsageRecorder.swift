//
//  UsageRecorder.swift
//  Ethernet Monitor
//
//  Low-frequency background sampling into the persisted usage recap.
//

import AppKit
import Foundation

/// Recording surface the facade depends on; tests and previews inject frozen doubles.
@MainActor
protocol UsageTracking: AnyObject {
	var history: UsageHistory { get }
	var isRunning: Bool { get }
	var onChange: (() -> Void)? { get set }

	func load() async
	func setInterface(_ name: String)
	func start(interval: TimeInterval?)
	func stop(flush: Bool)
	func clear()
}

/// Samples the active interface even while the popover is closed, at a much
/// slower cadence than the live graph. MainActor-only.
@MainActor
final class UsageRecorder: UsageTracking {
	static nonisolated let defaultInterval: TimeInterval = AppSettingsDefaults.usageInterval

	private let store: UsageHistoryStoring
	private let engine: SamplingEngine
	private var interval: TimeInterval
	private var lastSavedHour: Date?
	private var hasLoaded = false
	private var generation = 0
	private let saveQueue = DispatchQueue(label: "UsageRecorder.save")
	private var sleepObserver: NSObjectProtocol?
	private var terminateObserver: NSObjectProtocol?

	private(set) var history = UsageHistory()

	/// Fires after each sample, load, or clear so the facade republishes.
	var onChange: (() -> Void)?

	init(
		interval: TimeInterval = UsageRecorder.defaultInterval,
		byteProvider: InterfaceByteCountProviding? = nil,
		store: UsageHistoryStoring? = nil
	) {
		self.interval = interval
		self.store = store ?? FileUsageHistoryStore()
		self.engine = SamplingEngine(byteProvider: byteProvider, interval: interval)

		engine.onDelta = { [weak self] delta in
			MainActor.assumeIsolated {
				self?.apply(delta)
			}
		}
		installLifecycleObservers()
	}

	deinit {
		if let sleepObserver {
			NSWorkspace.shared.notificationCenter.removeObserver(sleepObserver)
		}
		if let terminateObserver {
			NotificationCenter.default.removeObserver(terminateObserver)
		}
	}

	// MARK: - Persistence

	func load() async {
		guard !hasLoaded else {
			return
		}
		hasLoaded = true
		let generation = self.generation
		let loaded = await store.load()
		// A clear landed while the read was in flight; it wins.
		guard generation == self.generation else {
			return
		}
		history = loaded
		onChange?()
	}

	/// Writes the current recap on a serial queue, so queued saves land in order.
	func flush() {
		let snapshot = history
		let store = self.store
		saveQueue.async {
			store.save(snapshot)
		}
	}

	/// Last-resort write on quit: drains queued saves, then writes the latest.
	func flushSynchronously() {
		let snapshot = history
		let store = self.store
		saveQueue.sync {
			store.save(snapshot)
		}
	}

	func clear() {
		generation += 1
		hasLoaded = true
		history = UsageHistory()
		engine.resetBaseline()
		lastSavedHour = nil
		onChange?()
		flush()
	}

	// MARK: - Lifecycle

	var isRunning: Bool {
		engine.isRunning
	}

	func setInterface(_ name: String) {
		engine.setInterface(name)
	}

	func start(interval: TimeInterval? = nil) {
		let next = interval ?? self.interval
		if engine.isRunning, next == self.interval {
			return
		}
		stop(flush: false)
		self.interval = next
		engine.start(interval: next, toleranceFloor: 1)
	}

	func stop(flush: Bool = true) {
		guard engine.isRunning else {
			return
		}
		engine.stop()
		if flush {
			self.flush()
		}
	}

	// MARK: - Sampling

	/// Internal so tests can drive the aggregation without a timer.
	func record(
		_ counts: InterfaceByteCounts,
		at date: Date,
		uptime: TimeInterval,
		interface: String
	) {
		guard interface == engine.interfaceName else {
			return
		}
		engine.feed(
			ByteCounterReading(
				counts: counts,
				date: date,
				uptime: uptime
			)
		)
	}

	private func apply(_ delta: CounterDelta) {
		guard delta.downloaded > 0 || delta.uploaded > 0 else {
			return
		}

		history.record(
			downloaded: delta.downloaded,
			uploaded: delta.uploaded,
			downloadRate: delta.downloadRate,
			uploadRate: delta.uploadRate,
			at: delta.date
		)
		onChange?()
		saveIfHourChanged(at: delta.date)
	}

	// MARK: - Helpers

	/// Flushes on the first sample of a new hour, which is as often as the
	/// hourly buckets can change.
	private func saveIfHourChanged(at date: Date) {
		let hour = Calendar.current.dateInterval(of: .hour, for: date)?.start ?? date
		guard let lastSavedHour else {
			self.lastSavedHour = hour
			return
		}
		guard hour != lastSavedHour else {
			return
		}
		self.lastSavedHour = hour
		history.prune(now: date)
		flush()
	}

	private func installLifecycleObservers() {
		sleepObserver = NSWorkspace.shared.notificationCenter.addObserver(
			forName: NSWorkspace.willSleepNotification,
			object: nil,
			queue: .main
		) { [weak self] _ in
			MainActor.assumeIsolated {
				self?.flush()
			}
		}
		terminateObserver = NotificationCenter.default.addObserver(
			forName: NSApplication.willTerminateNotification,
			object: nil,
			queue: nil
		) { [weak self] _ in
			MainActor.assumeIsolated {
				self?.flushSynchronously()
			}
		}
	}
}
