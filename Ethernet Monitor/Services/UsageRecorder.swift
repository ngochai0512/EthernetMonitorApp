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
	/// A read this much later than expected means a sleep or a stall, so the
	/// delta is real traffic but not a real sustained rate.
	static nonisolated let gapMultiplier: Double = 2.5

	private let byteProvider: InterfaceByteCountProviding
	private let store: UsageHistoryStoring
	private var timer: Timer?
	private var interval: TimeInterval
	private var interfaceName = "-"
	private var lastCounts: InterfaceByteCounts?
	private var lastReadUptime: TimeInterval?
	private var lastReadDate: Date?
	private var sampleInFlight = false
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
		lastCounts = nil
		lastReadUptime = nil
		lastReadDate = nil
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
		resetBaseline()
	}

	func start(interval: TimeInterval? = nil) {
		let next = interval ?? self.interval
		if timer != nil, next == self.interval {
			return
		}
		stop(flush: false)
		self.interval = next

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
		guard interfaceName != "-", !interfaceName.isEmpty, !sampleInFlight else {
			return
		}
		sampleInFlight = true
		let name = interfaceName
		let date = Date()
		let uptime = ProcessInfo.processInfo.systemUptime
		Task { [weak self] in
			guard let self else {
				return
			}
			let counts = await self.byteProvider.counts(for: name)
			self.sampleInFlight = false
			self.record(counts, at: date, uptime: uptime, interface: name)
		}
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

		let previous = lastCounts
		let previousUptime = lastReadUptime
		let previousDate = lastReadDate
		lastCounts = counts
		lastReadUptime = uptime
		lastReadDate = date

		guard let previous, let previousUptime, let previousDate else {
			return
		}

		let downloaded = counts.received >= previous.received
			? counts.received - previous.received
			: counts.received
		let uploaded = counts.sent >= previous.sent
			? counts.sent - previous.sent
			: counts.sent
		guard downloaded > 0 || uploaded > 0 else {
			return
		}

		let elapsed = uptime - previousUptime
		let wallElapsed = date.timeIntervalSince(previousDate)
		let isGap = elapsed <= 0
			|| elapsed > interval * Self.gapMultiplier
			|| wallElapsed > interval * Self.gapMultiplier

		history.record(
			downloaded: downloaded,
			uploaded: uploaded,
			downloadRate: isGap ? nil : Double(downloaded) / elapsed,
			uploadRate: isGap ? nil : Double(uploaded) / elapsed,
			at: date
		)
		onChange?()
		saveIfHourChanged(at: date)
	}

	// MARK: - Helpers

	private func resetBaseline() {
		lastCounts = nil
		lastReadUptime = nil
		lastReadDate = nil
	}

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
