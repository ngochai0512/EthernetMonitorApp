//
//  ThroughputMonitorTests.swift
//  Ethernet MonitorTests
//
//  Live sampling: baselines, measured intervals, smoothing, and the timer.
//

import Foundation
import Testing
@testable import Ethernet_Monitor

@Suite("ThroughputMonitor", .serialized)
@MainActor
struct ThroughputMonitorTests {
	private let start = Date(timeIntervalSince1970: 1_700_000_000)

	private func makeMonitor(interval: TimeInterval = 0.5) -> ThroughputMonitor {
		let monitor = ThroughputMonitor(interval: interval, byteProvider: FixedByteProvider())
		monitor.setInterface("en0")
		return monitor
	}

	private func reading(
		_ received: UInt64,
		_ sent: UInt64,
		at uptime: TimeInterval
	) -> ByteCounterReading {
		ByteCounterReading(
			counts: InterfaceByteCounts(received: received, sent: sent),
			date: start.addingTimeInterval(uptime),
			uptime: uptime
		)
	}

	// MARK: - Configuration

	@Test func maxSamplesScalesWithInterval() {
		#expect(ThroughputMonitor.Configuration(interval: 0.5).maxSamples == 130) // 60/0.5+10
		#expect(ThroughputMonitor.Configuration(interval: 1.0).maxSamples == 70)
		#expect(ThroughputMonitor.Configuration(interval: 2.0).maxSamples == 40)
		#expect(ThroughputMonitor.Configuration(interval: 60.0).maxSamples == 20) // Floor of 20.
		#expect(ThroughputMonitor.Configuration(interval: 0.25).maxSamples == 250)
	}

	// MARK: - State transitions (no timer)

	@Test func initialStateIsZero() {
		let monitor = makeMonitor()
		#expect(monitor.downloadRate == 0)
		#expect(monitor.uploadRate == 0)
		#expect(monitor.rateHistory.isEmpty)
	}

	@Test func setInterfaceResetsRatesButKeepsHistory() {
		let monitor = makeMonitor()
		monitor.ingest(reading(0, 0, at: 0))
		monitor.ingest(reading(1_000, 500, at: 0.5))
		#expect(monitor.downloadRate > 0)

		monitor.setInterface("en1")

		#expect(monitor.downloadRate == 0)
		#expect(monitor.uploadRate == 0)
		#expect(monitor.rateHistory.count == 1)
	}

	@Test func setSameInterfaceIsNoOp() {
		let monitor = makeMonitor()
		monitor.ingest(reading(0, 0, at: 0))
		monitor.ingest(reading(1_000, 500, at: 0.5))

		monitor.setInterface("en0")

		#expect(monitor.downloadRate > 0)
	}

	@Test func resetRatesClearsTheDisplay() {
		let monitor = makeMonitor()
		monitor.ingest(reading(0, 0, at: 0))
		monitor.ingest(reading(1_000, 500, at: 0.5))

		monitor.resetRates()

		#expect(monitor.downloadRate == 0)
		#expect(monitor.uploadRate == 0)
	}

	@Test func stopWithoutKeepClearsRates() {
		let monitor = makeMonitor()
		monitor.ingest(reading(0, 0, at: 0))
		monitor.ingest(reading(1_000, 500, at: 0.5))

		monitor.stop(keepRates: false)

		#expect(monitor.downloadRate == 0)
		#expect(monitor.uploadRate == 0)
	}

	@Test func stopWithKeepPreservesRates() {
		let monitor = makeMonitor()
		monitor.ingest(reading(0, 0, at: 0))
		monitor.ingest(reading(1_000, 500, at: 0.5))

		monitor.stop(keepRates: true)

		#expect(monitor.downloadRate > 0)
		#expect(monitor.uploadRate > 0)
	}

	@Test func resumeClearsThePreviousSession() {
		let monitor = makeMonitor()
		monitor.ingest(reading(0, 0, at: 0))
		monitor.ingest(reading(1_000, 500, at: 0.5))
		monitor.stop(keepRates: true)

		monitor.start(interval: 0.5)

		#expect(monitor.downloadRate == 0)
		#expect(monitor.uploadRate == 0)
		monitor.stop()
	}

	@Test func isRunningTracksLifecycle() {
		let monitor = makeMonitor(interval: 60)
		#expect(!monitor.isRunning)
		monitor.start(interval: 60)
		#expect(monitor.isRunning)
		monitor.stop(keepRates: true)
		#expect(!monitor.isRunning)
	}

	@Test func startIsIdempotentForSameInterval() {
		let monitor = makeMonitor()
		monitor.start(interval: 0.5)
		monitor.start(interval: 0.5) // Second call must early-return, not double-schedule.
		#expect(monitor.isRunning)
		monitor.stop()
	}

	// MARK: - Measured intervals

	@Test func firstReadingOnlySeedsTheBaseline() {
		let monitor = makeMonitor()
		monitor.ingest(reading(1_000, 500, at: 0))

		#expect(monitor.downloadRate == 0)
		#expect(monitor.rateHistory.isEmpty)
	}

	@Test func rateUsesMeasuredElapsedNotTheNominalInterval() {
		let monitor = makeMonitor(interval: 0.5)
		monitor.ingest(reading(0, 0, at: 0))
		// The read landed 1s late; dividing by 0.5 would double the rate.
		monitor.ingest(reading(1_000, 500, at: 1.0))

		#expect(monitor.downloadRate == 1_000)
		#expect(monitor.uploadRate == 500)
		#expect(monitor.rateHistory.last?.download == 1_000)
	}

	@Test func failedReadKeepsTheBaseline() {
		let monitor = makeMonitor(interval: 0.5)
		monitor.ingest(reading(0, 0, at: 0))
		monitor.ingest(nil)
		monitor.ingest(reading(1_000, 500, at: 1.0))

		#expect(monitor.downloadRate == 1_000)
		#expect(monitor.rateHistory.count == 1)
	}

	@Test func gapSkipsTheRateButKeepsTheBaseline() {
		let monitor = makeMonitor(interval: 0.5)
		monitor.ingest(reading(0, 0, at: 0))
		// 10s late is a stall: real bytes, not a real sustained rate.
		monitor.ingest(reading(1_000_000, 500_000, at: 10))

		#expect(monitor.rateHistory.isEmpty)
		#expect(monitor.downloadRate == 0)

		monitor.ingest(reading(1_001_000, 500_500, at: 10.5))
		#expect(monitor.downloadRate == 2_000)
	}

	@Test func counterResetRebaselinesInsteadOfSpiking() {
		let monitor = makeMonitor(interval: 0.5)
		monitor.ingest(reading(9_000_000, 4_000_000, at: 0))
		monitor.ingest(reading(0, 0, at: 0.5))

		#expect(monitor.rateHistory.isEmpty)
		#expect(monitor.downloadRate == 0)

		monitor.ingest(reading(1_000, 500, at: 1.0))
		#expect(monitor.downloadRate == 2_000)
	}

	@Test func sleepProducesNoRate() {
		let monitor = makeMonitor(interval: 0.5)
		monitor.ingest(reading(0, 0, at: 0))
		// Time moved on the wall clock, but the monotonic clock stalled.
		monitor.ingest(
			ByteCounterReading(
				counts: InterfaceByteCounts(received: 9_000, sent: 4_000),
				date: start.addingTimeInterval(7_200),
				uptime: 0
			)
		)

		#expect(monitor.rateHistory.isEmpty)
		#expect(monitor.downloadRate == 0)
	}

	@Test func idleTicksDecayTheDisplayToZero() {
		let monitor = makeMonitor(interval: 0.5)
		monitor.ingest(reading(0, 0, at: 0))
		monitor.ingest(reading(10_000, 5_000, at: 0.5))
		#expect(monitor.downloadRate > 0)

		// Zero deltas: the window empties of the old samples.
		monitor.ingest(reading(10_000, 5_000, at: 1.0))
		monitor.ingest(reading(10_000, 5_000, at: 1.5))
		monitor.ingest(reading(10_000, 5_000, at: 2.0))

		#expect(monitor.downloadRate == 0)
		#expect(monitor.uploadRate == 0)
		// The graph still records the zero samples.
		#expect(monitor.rateHistory.count == 4)
	}

	@Test func historyIsCappedAtConfiguration() {
		let monitor = makeMonitor(interval: 60) // 20 samples.
		monitor.ingest(reading(0, 0, at: 0))
		for index in 1...30 {
			let uptime = TimeInterval(index) * 60
			monitor.ingest(reading(UInt64(index) * 1_000, 0, at: uptime))
		}

		#expect(monitor.rateHistory.count == 20)
	}

	@Test func onUpdateFiresPerSample() {
		let monitor = makeMonitor()
		var updates = 0
		monitor.onUpdate = {
			updates += 1
		}
		monitor.ingest(reading(0, 0, at: 0))
		#expect(updates == 0) // Baseline is not a sample.

		monitor.ingest(reading(1_000, 500, at: 0.5))
		#expect(updates == 1)
	}

	// MARK: - Timer

	@Test func timerSamplesWithTheInjectedProvider() async throws {
		let provider = CountingByteProvider(step: 1_000, elapsed: 0.03, sentStep: 500)
		let monitor = ThroughputMonitor(interval: 0.03, byteProvider: provider)
		monitor.setInterface("en0")

		monitor.start(interval: 0.03, resetHistory: true)
		try await Task.sleep(nanoseconds: 200_000_000)
		monitor.stop(keepRates: true)

		#expect(!monitor.rateHistory.isEmpty)
		// Every interval carries the same delta, so the mean is exact.
		#expect(abs(monitor.downloadRate - 1_000 / 0.03) < 0.001)
	}

	@Test func timerIgnoresDashInterface() async throws {
		let provider = CountingByteProvider(step: 1_000, elapsed: 0.03, sentStep: 500)
		let monitor = ThroughputMonitor(interval: 0.03, byteProvider: provider)
		monitor.setInterface("-")

		monitor.start(interval: 0.03, resetHistory: true)
		try await Task.sleep(nanoseconds: 120_000_000)
		monitor.stop(keepRates: true)

		#expect(monitor.rateHistory.isEmpty)
	}
}

/// Counters that advance by a fixed step per read, so rates are exact and
/// independent of how late the timer actually fired.
private final class CountingByteProvider: InterfaceByteCountProviding, @unchecked Sendable {
	private let lock = NSLock()
	private let step: UInt64
	private let sentStep: UInt64
	private let elapsed: TimeInterval
	private var received: UInt64 = 0
	private var sent: UInt64 = 0
	private var uptime: TimeInterval = 0

	init(step: UInt64, elapsed: TimeInterval, sentStep: UInt64) {
		self.step = step
		self.elapsed = elapsed
		self.sentStep = sentStep
	}

	func counts(for interface: String) -> ByteCounterReading? {
		lock.withLock {
			received += step
			sent += sentStep
			uptime += elapsed
			return ByteCounterReading(
				counts: InterfaceByteCounts(received: received, sent: sent),
				date: Date(),
				uptime: uptime
			)
		}
	}
}
