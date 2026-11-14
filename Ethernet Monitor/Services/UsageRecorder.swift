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

	private let byteProvider: InterfaceByteCountProviding
	private let store: UsageHistoryStoring
	private var timer: Timer?
	private var interval: TimeInterval
	private var interfaceName = "-"
	private var estimator: RateEstimator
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
		self.estimator = RateEstimator(interval: interval)
		self.byteProvider = byteProvider ?? SystemInterfaceByteCountProvider()
		self.store = store ?? FileUsageHistoryStore()
		installLifecycleObservers()
	}

	deinit {
		timer?.invalidate()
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
		estimator.reset()
		lastSavedHour = nil
		onChange?()
		flush()
	}

	// MARK: - Lifecycle

	var isRunning: Bool {
		timer != nil
	}

	func setInterface(_ name: String) {
		guard name != interfaceName else {
			return
		}
		interfaceName = name
		estimator.reset()
	}

	func start(interval: TimeInterval? = nil) {
		let next = interval ?? self.interval
		if timer != nil, next == self.interval {
			return
		}
		stop(flush: false)
		self.interval = next
		// A cadence change must not divide one interval's bytes by the other.
		estimator.interval = next
		estimator.reset()

		let timer = Timer.scheduledTimer(withTimeInterval: next, repeats: true) { [weak self] _ in
			MainActor.assumeIsolated {
				self?.tick()
			}
		}
		// Let the kernel coalesce this timer with others to cut wakeups.
		timer.tolerance = max(1, next * 0.1)
		self.timer = timer
		tick()
	}

	func stop(flush: Bool = true) {
		guard timer != nil else {
			return
		}
		timer?.invalidate()
		timer = nil
		if flush {
			self.flush()
		}
	}

	// MARK: - Sampling

	private func tick() {
		guard interfaceName != "-", !interfaceName.isEmpty else {
			return
		}
		ingest(byteProvider.counts(for: interfaceName))
	}

	/// Internal so tests can drive the aggregation without a timer.
	func record(
		_ counts: InterfaceByteCounts,
		at date: Date,
		uptime: TimeInterval,
		interface: String
	) {
		guard interface == interfaceName else {
			return
		}
		ingest(
			ByteCounterReading(
				counts: counts,
				date: date,
				uptime: uptime
			)
		)
	}

	private func ingest(_ reading: ByteCounterReading?) {
		guard let reading else {
			return
		}
		guard let result = estimator.consume(reading) else {
			return
		}
		guard case .sample(let delta) = result else {
			return
		}
		guard delta.downloaded > 0 || delta.uploaded > 0 else {
			return
		}

		history.record(
			downloaded: delta.downloaded,
			uploaded: delta.uploaded,
			downloadRate: delta.downloadRate,
			uploadRate: delta.uploadRate,
			at: reading.date
		)
		onChange?()
		saveIfHourChanged(at: reading.date)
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
