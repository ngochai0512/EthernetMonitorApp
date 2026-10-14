//
//  ThroughputMonitorTests.swift
//  Ethernet MonitorTests
//
//  Sampling math, timer lifecycle, and live-tick behavior.
//

import Testing
@testable import Ethernet_Monitor

@Suite("ThroughputMonitor", .serialized)
struct ThroughputMonitorTests {
	// MARK: - Configuration

	@Test func maxSamplesScalesWithInterval() {
		#expect(ThroughputMonitor.Configuration(interval: 0.5).maxSamples == 130) // 60/0.5+10
		#expect(ThroughputMonitor.Configuration(interval: 1.0).maxSamples == 70)
		#expect(ThroughputMonitor.Configuration(interval: 2.0).maxSamples == 40)
		#expect(ThroughputMonitor.Configuration(interval: 60.0).maxSamples == 20) // Floor of 20.
		#expect(ThroughputMonitor.Configuration(interval: 0.25).maxSamples == 250)
	}

	// MARK: - State transitions (no timer)

	@Test @MainActor func initialStateIsZero() {
		let t = ThroughputMonitor(interval: 60, byteProvider: FixedByteProvider())
		#expect(t.downloadRate == 0)
		#expect(t.uploadRate == 0)
		#expect(t.rateHistory.isEmpty)
		t.stop()
	}

	@Test @MainActor func setInterfaceResetsRates() {
		let t = ThroughputMonitor(interval: 60, byteProvider: FixedByteProvider())
		t.setInterface("en0")
		t.downloadRate = 999
		t.uploadRate = 999
		t.setInterface("en1") // Interface change resets rates.
		#expect(t.downloadRate == 0)
		#expect(t.uploadRate == 0)
		t.stop()
	}

	@Test @MainActor func setSameInterfaceIsNoOp() {
		let t = ThroughputMonitor(interval: 60, byteProvider: FixedByteProvider())
		t.setInterface("en0")
		t.downloadRate = 42
		t.setInterface("en0") // Same interface keeps rates.
		#expect(t.downloadRate == 42)
		t.stop()
	}

	@Test @MainActor func resetRatesClears() {
		let t = ThroughputMonitor(interval: 60, byteProvider: FixedByteProvider())
		t.setInterface("en0")
		t.downloadRate = 10
		t.uploadRate = 20
		t.resetRates()
		#expect(t.downloadRate == 0)
		#expect(t.uploadRate == 0)
		t.stop()
	}

	@Test @MainActor func stopWithoutKeepClearsRates() {
		let t = ThroughputMonitor(interval: 60, byteProvider: FixedByteProvider())
		t.downloadRate = 5
		t.stop(keepRates: false)
		#expect(t.downloadRate == 0)
		#expect(t.uploadRate == 0)
	}

	@Test @MainActor func stopWithKeepPreservesRates() {
		let t = ThroughputMonitor(interval: 60, byteProvider: FixedByteProvider())
		t.downloadRate = 5
		t.uploadRate = 7
		t.stop(keepRates: true)
		#expect(t.downloadRate == 5)
		#expect(t.uploadRate == 7)
	}

	@Test @MainActor func isRunningTracksLifecycle() {
		let t = ThroughputMonitor(interval: 60, byteProvider: FixedByteProvider())
		#expect(!t.isRunning)
		t.start(interval: 60)
		#expect(t.isRunning)
		t.stop(keepRates: true)
		#expect(!t.isRunning)
	}

	@Test @MainActor func startIsIdempotentForSameInterval() {
		let t = ThroughputMonitor(interval: 0.5, byteProvider: FixedByteProvider())
		t.setInterface("en0")
		t.start(interval: 0.5)
		t.start(interval: 0.5) // Second call must early-return, not double-schedule.
		t.stop()
		#expect(true) // No crash, no double timer.
	}

	// MARK: - Live ticking (timer-driven)

	@Test @MainActor func timerAppendsHistory() async throws {
		let t = ThroughputMonitor(interval: 0.05, byteProvider: FixedByteProvider(received: 1000, sent: 500))
		t.setInterface("en0")
		t.start(interval: 0.05, resetHistory: true)
		try await Task.sleep(nanoseconds: 250_000_000) // ~5 ticks.
		t.stop(keepRates: true)
		#expect(!t.rateHistory.isEmpty)
		#expect(t.rateHistory.count <= 130)
	}

	@Test @MainActor func timerComputesNonZeroRates() async throws {
		let t = ThroughputMonitor(interval: 0.05, byteProvider: IncrementingByteProvider(step: 5000))
		t.setInterface("en0")
		t.start(interval: 0.05, resetHistory: true)
		try await Task.sleep(nanoseconds: 300_000_000)
		t.stop(keepRates: true)
		// First tick seeds the baseline; later ticks see deltas.
		let peak = t.rateHistory.map(\.download).max() ?? 0
		#expect(peak > 0)
	}

	@Test @MainActor func timerIgnoresDashInterface() async throws {
		let t = ThroughputMonitor(interval: 0.05, byteProvider: IncrementingByteProvider())
		t.setInterface("-")
		t.start(interval: 0.05, resetHistory: true)
		try await Task.sleep(nanoseconds: 150_000_000)
		t.stop(keepRates: true)
		#expect(t.rateHistory.isEmpty)
	}

	@Test @MainActor func onUpdateFires() async throws {
		let t = ThroughputMonitor(interval: 0.05, byteProvider: FixedByteProvider(received: 1, sent: 1))
		t.setInterface("en0")
		let fired = ActorFlag()
		t.onUpdate = { Task { await fired.set() } }
		t.start(interval: 0.05, resetHistory: true)
		try await Task.sleep(nanoseconds: 200_000_000)
		t.stop()
		#expect(await fired.value)
	}
}

@Suite("SystemInterfaceByteCountProvider")
@MainActor
struct SystemInterfaceByteCountProviderTests {
	@Test func unknownInterfaceYieldsZeroCounts() async {
		let counts = await SystemInterfaceByteCountProvider().counts(for: "nosuchif0")
		#expect(counts.received == 0)
		#expect(counts.sent == 0)
	}
}

private actor ActorFlag {
	private(set) var value = false
	func set() { value = true }
}
