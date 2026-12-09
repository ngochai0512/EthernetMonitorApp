//
//  TrafficStateTests.swift
//  Ethernet MonitorTests
//
//  Sampling policy and rate forwarding.
//

import Foundation
import Testing
@testable import Ethernet_Monitor

@Suite("Traffic state")
@MainActor
struct TrafficStateTests {
	private func makeState() -> (TrafficState, MockThroughputSampler) {
		let sampler = MockThroughputSampler()
		let state = TrafficState(throughput: sampler, interval: 0.5)
		return (state, sampler)
	}

	@Test func startsStoppedWhileDisconnected() {
		let (state, sampler) = makeState()
		state.setMenuBarNeedsRates(true)
		#expect(!state.isSampling)
		#expect(sampler.starts.isEmpty)
	}

	@Test func visibilityStartsAndStopsSampling() {
		let (state, sampler) = makeState()
		state.setConnected(true)
		state.setMenuBarNeedsRates(true)
		#expect(state.isSampling)
		#expect(sampler.starts.last?.interval == 0.5)

		state.setMenuBarNeedsRates(false)
		#expect(!state.isSampling)
		#expect(sampler.stops.last == true)

		state.setPopoverVisible(true)
		#expect(state.isSampling)
		#expect(state.isPopoverVisible)

		state.setPopoverVisible(false)
		#expect(!state.isPopoverVisible)
	}

	@Test func intervalChangeRestartsWithTheNewInterval() {
		let (state, sampler) = makeState()
		state.setConnected(true)
		state.setMenuBarNeedsRates(true)
		state.setGraphInterval(2.0)
		#expect(sampler.starts.last?.interval == 2.0)
	}

	@Test func disconnectStopsSampling() {
		let (state, _) = makeState()
		state.setConnected(true)
		state.setMenuBarNeedsRates(true)
		state.setConnected(false)
		#expect(!state.isSampling)
	}

	@Test func samplerUpdatesAreForwarded() {
		let (state, sampler) = makeState()
		sampler.downloadRate = 10
		sampler.uploadRate = 2
		sampler.rateHistory = [RateSample(date: .now, download: 10, upload: 2)]
		sampler.emit()
		#expect(state.downloadRate == 10)
		#expect(state.uploadRate == 2)
		#expect(state.rateHistory.count == 1)
	}

	@Test func interfaceChangeResetsRatesButKeepsHistory() {
		let (state, sampler) = makeState()
		sampler.downloadRate = 10
		sampler.rateHistory = [RateSample(date: .now, download: 10, upload: 2)]
		state.setInterface("en7")
		#expect(sampler.requestedInterfaces == ["en7"])
		#expect(state.downloadRate == 0)
		#expect(state.rateHistory.count == 1)
	}

	@Test func stoppingWithoutKeepRatesDropsCurrentRates() {
		let (state, sampler) = makeState()
		sampler.downloadRate = 10
		sampler.uploadRate = 2
		state.stopByteCounter(keepRates: false)
		#expect(state.downloadRate == 0)
		#expect(state.uploadRate == 0)
	}

	@Test func stoppingWithKeepRatesPreservesCurrentRates() {
		let (state, sampler) = makeState()
		sampler.downloadRate = 10
		state.stopByteCounter(keepRates: true)
		#expect(state.downloadRate == 10)
	}

	@Test func shouldSampleMatrix() {
		#expect(!TrafficState.shouldSampleRates(wantsRates: false, isConnected: true))
		#expect(!TrafficState.shouldSampleRates(wantsRates: true, isConnected: false))
		#expect(!TrafficState.shouldSampleRates(wantsRates: false, isConnected: false))
		#expect(TrafficState.shouldSampleRates(wantsRates: true, isConnected: true))
	}
}
