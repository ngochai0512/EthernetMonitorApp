//
//  UsageRecorderTests.swift
//  Ethernet MonitorTests
//
//  Sampling math, gap handling, baselines, and lifecycle.
//

import Foundation
import Testing
@testable import Ethernet_Monitor

@Suite("UsageRecorder")
@MainActor
struct UsageRecorderTests {
	private let start = Date(timeIntervalSince1970: 1_700_000_000)

	private func makeRecorder(interval: TimeInterval = 60) -> (UsageRecorder, MockUsageHistoryStore) {
		let store = MockUsageHistoryStore()
		let recorder = UsageRecorder(
			interval: interval,
			byteProvider: FixedByteProvider(),
			store: store
		)
		recorder.setInterface("en0")
		return (recorder, store)
	}

	private func counts(_ received: UInt64, _ sent: UInt64) -> InterfaceByteCounts {
		InterfaceByteCounts(received: received, sent: sent)
	}

	// MARK: - Sampling

	@Test func firstSampleOnlySeedsTheBaseline() {
		let (recorder, _) = makeRecorder()
		recorder.record(counts(1_000, 500), at: start, uptime: 0, interface: "en0")

		#expect(recorder.history.isEmpty)
	}

	@Test func secondSampleAddsTheDeltaAndRates() {
		let (recorder, _) = makeRecorder()
		recorder.record(counts(1_000, 500), at: start, uptime: 0, interface: "en0")
		recorder.record(
			counts(3_000, 1_500),
			at: start.addingTimeInterval(60),
			uptime: 60,
			interface: "en0"
		)

		let day = recorder.history.days.first
		#expect(day?.downloaded == 2_000)
		#expect(day?.uploaded == 1_000)
		#expect(abs((day?.peakDownload ?? 0) - 2_000.0 / 60) < 0.001)
		#expect(abs((day?.peakUpload ?? 0) - 1_000.0 / 60) < 0.001)
	}

	@Test func sleepGapCountsBytesButNotARate() {
		let (recorder, _) = makeRecorder()
		recorder.record(counts(1_000, 500), at: start, uptime: 0, interface: "en0")
		recorder.record(
			counts(4_000, 2_500),
			at: start.addingTimeInterval(7_200),
			uptime: 7_200,
			interface: "en0"
		)

		#expect(recorder.history.days.first?.downloaded == 3_000)
		#expect(recorder.history.days.first?.uploaded == 2_000)
		#expect(!recorder.history.peak.hasValues)
	}

	@Test func wallClockGapAlsoSuppressesTheRate() {
		let (recorder, _) = makeRecorder()
		recorder.record(counts(1_000, 500), at: start, uptime: 0, interface: "en0")
		recorder.record(
			counts(2_000, 1_000),
			at: start.addingTimeInterval(7_200),
			uptime: 60,
			interface: "en0"
		)

		#expect(recorder.history.days.first?.downloaded == 1_000)
		#expect(!recorder.history.peak.hasValues)
	}

	@Test func counterResetDropsTheDeltaAndRebaselines() {
		let (recorder, _) = makeRecorder()
		recorder.record(counts(9_000, 4_000), at: start, uptime: 0, interface: "en0")
		recorder.record(
			counts(500, 250),
			at: start.addingTimeInterval(60),
			uptime: 60,
			interface: "en0"
		)

		#expect(recorder.history.isEmpty)

		recorder.record(
			counts(1_500, 750),
			at: start.addingTimeInterval(120),
			uptime: 120,
			interface: "en0"
		)
		#expect(recorder.history.days.first?.downloaded == 1_000)
		#expect(recorder.history.days.first?.uploaded == 500)
	}

	@Test func interfaceChangeResetsTheBaseline() {
		let (recorder, _) = makeRecorder()
		recorder.record(counts(1_000, 500), at: start, uptime: 0, interface: "en0")
		recorder.setInterface("en1")
		recorder.record(
			counts(5_000, 2_500),
			at: start.addingTimeInterval(60),
			uptime: 60,
			interface: "en1"
		)
		#expect(recorder.history.isEmpty)

		recorder.record(
			counts(6_000, 3_000),
			at: start.addingTimeInterval(120),
			uptime: 120,
			interface: "en1"
		)
		#expect(recorder.history.days.first?.downloaded == 1_000)
	}

	@Test func samplesForAnotherInterfaceAreIgnored() {
		let (recorder, _) = makeRecorder()
		recorder.record(counts(1_000, 500), at: start, uptime: 0, interface: "en9")

		#expect(recorder.history.isEmpty)
	}

	@Test func onChangeFiresOncePerRecordedSample() {
		let (recorder, _) = makeRecorder()
		var changes = 0
		recorder.onChange = {
			changes += 1
		}
		recorder.record(counts(1_000, 500), at: start, uptime: 0, interface: "en0")
		#expect(changes == 0) // First sample is only the baseline.

		recorder.record(
			counts(2_000, 1_000),
			at: start.addingTimeInterval(60),
			uptime: 60,
			interface: "en0"
		)
		#expect(changes == 1)
	}

	// MARK: - Persistence

	@Test func loadReplacesLocalState() async {
		var seeded = UsageHistory()
		seeded.record(
			downloaded: 10,
			uploaded: 20,
			downloadRate: nil,
			uploadRate: nil,
			at: start
		)
		let store = MockUsageHistoryStore(history: seeded)
		let recorder = UsageRecorder(
			interval: 60,
			byteProvider: FixedByteProvider(),
			store: store
		)

		await recorder.load()
		#expect(recorder.history == seeded)
	}

	@Test func clearEmptiesTheRecap() {
		let (recorder, _) = makeRecorder()
		recorder.record(counts(1_000, 500), at: start, uptime: 0, interface: "en0")
		recorder.record(
			counts(2_000, 1_000),
			at: start.addingTimeInterval(60),
			uptime: 60,
			interface: "en0"
		)
		recorder.clear()

		#expect(recorder.history.isEmpty)
	}

	@Test func clearBeforeLoadWins() async {
		var seeded = UsageHistory()
		seeded.record(
			downloaded: 10,
			uploaded: 20,
			downloadRate: nil,
			uploadRate: nil,
			at: start
		)
		let store = MockUsageHistoryStore(history: seeded)
		let recorder = UsageRecorder(
			interval: 60,
			byteProvider: FixedByteProvider(),
			store: store
		)

		recorder.clear()
		await recorder.load()

		#expect(recorder.history.isEmpty)
	}

	@Test func synchronousFlushWritesTheLatestSnapshot() {
		let (recorder, store) = makeRecorder()
		recorder.record(counts(1_000, 500), at: start, uptime: 0, interface: "en0")
		recorder.record(
			counts(2_000, 1_000),
			at: start.addingTimeInterval(60),
			uptime: 60,
			interface: "en0"
		)

		recorder.flushSynchronously()

		#expect(store.history == recorder.history)
	}

	// MARK: - Lifecycle

	@Test func startAndStopTrackTheTimer() {
		let (recorder, _) = makeRecorder()
		#expect(!recorder.isRunning)
		recorder.start()
		#expect(recorder.isRunning)
		recorder.stop(flush: false)
		#expect(!recorder.isRunning)
	}
}
