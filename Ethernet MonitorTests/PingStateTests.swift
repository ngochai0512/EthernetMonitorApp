//
//  PingStateTests.swift
//  Ethernet MonitorTests
//
//  Ping phase machine, result callback, and reset behavior.
//

import Foundation
import Testing
@testable import Ethernet_Monitor

@Suite("Ping State")
struct PingStateTests {
	@Test @MainActor func performPublishesAndReportsResult() async {
		let state = PingState(service: MockPingService())
		var reported: [(host: String, result: PingResult)] = []
		state.onResult = { host, result in
			reported.append((host, result))
		}

		await state.perform(host: "192.168.1.1")

		#expect(state.isRunning == false)
		#expect(state.lastResult?.succeeded == true)
		#expect(state.lastRun != nil)
		#expect(reported.count == 1)
		#expect(reported.first?.host == "192.168.1.1")
	}

	@Test @MainActor func startShowsRunningThenFinishes() async {
		let state = PingState(service: MockPingService())

		state.start(host: "192.168.1.1")
		#expect(state.isRunning)

		await state.waitForRun()
		#expect(state.isRunning == false)
		#expect(state.lastResult?.succeeded == true)
	}

	@Test @MainActor func failureIsPublished() async {
		let failure = PingResult(sent: 3, received: 0, failure: .unreachable)
		let state = PingState(service: MockPingService(result: failure))

		await state.perform(host: "192.168.1.1")

		#expect(state.lastResult?.failure == .unreachable)
		#expect(state.lastResult?.succeeded == false)
	}

	@Test @MainActor func resetReturnsToIdle() async {
		let state = PingState(service: MockPingService())
		await state.perform(host: "192.168.1.1")

		state.reset()

		#expect(state.phase == .idle)
		#expect(state.lastResult == nil)
		#expect(state.lastRun == nil)
	}
}
