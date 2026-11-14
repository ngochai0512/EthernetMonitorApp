//
//  UsageStateTests.swift
//  Ethernet MonitorTests
//
//  Tracking policy and recap mirroring.
//

import Foundation
import Testing
@testable import Ethernet_Monitor

@Suite("Usage state")
@MainActor
struct UsageStateTests {
	private func freshDefaults() -> UserDefaults {
		UserDefaults(suiteName: "test.\(UUID().uuidString)")!
	}

	@Test func tracksOnlyWhenConnectedAndEnabled() {
		let recorder = MockUsageTracker()
		let state = UsageState(
			recorder: recorder,
			settings: AppSettings(defaults: freshDefaults())
		)

		state.setConnected(false)
		#expect(!state.isTrackingUsage)

		state.setConnected(true)
		#expect(state.isTrackingUsage)
		#expect(recorder.starts.last == AppSettingsDefaults.usageInterval)
	}

	@Test func disabledTrackingStopsRecorder() {
		let recorder = MockUsageTracker()
		let defaults = freshDefaults()
		defaults.set(false, forKey: AppStorageKeys.trackUsageHistory)
		let state = UsageState(recorder: recorder, settings: AppSettings(defaults: defaults))

		state.setConnected(true)
		#expect(!state.isTrackingUsage)
		#expect(recorder.starts.isEmpty)
		#expect(recorder.stops.last == true)
	}

	@Test func policyChangeAppliesWithoutALinkChange() {
		let recorder = MockUsageTracker()
		let defaults = freshDefaults()
		let state = UsageState(recorder: recorder, settings: AppSettings(defaults: defaults))
		state.setConnected(true)
		#expect(state.isTrackingUsage)

		defaults.set(false, forKey: AppStorageKeys.trackUsageHistory)
		state.policyChanged()
		#expect(!state.isTrackingUsage)
	}

	@Test func intervalChangeRestartsWithTheNewInterval() {
		let recorder = MockUsageTracker()
		let defaults = freshDefaults()
		let state = UsageState(recorder: recorder, settings: AppSettings(defaults: defaults))
		state.setConnected(true)

		defaults.set(120.0, forKey: AppStorageKeys.usageInterval)
		state.policyChanged()
		#expect(recorder.starts.last == 120)
	}

	@Test func recorderUpdatesAreMirrored() {
		let recorder = MockUsageTracker()
		let state = UsageState(recorder: recorder, settings: AppSettings(defaults: freshDefaults()))
		recorder.history = UsageHistory(
			days: [UsageDay(day: .now, downloaded: 1, uploaded: 2)]
		)
		recorder.emit()
		#expect(state.history.days.count == 1)
	}

	@Test func clearEmptiesHistoryAndRecorder() {
		let recorder = MockUsageTracker()
		let state = UsageState(recorder: recorder, settings: AppSettings(defaults: freshDefaults()))
		state.history = UsageHistory(
			days: [UsageDay(day: .now, downloaded: 1, uploaded: 2)]
		)
		state.clear()
		#expect(state.history.isEmpty)
		#expect(recorder.clears == 1)
	}

	@Test func loadDelegatesToRecorder() async {
		let recorder = MockUsageTracker()
		let state = UsageState(recorder: recorder, settings: AppSettings(defaults: freshDefaults()))
		await state.load()
		#expect(recorder.loads == 1)
	}
}
