//
//  RateEstimatorTests.swift
//  Ethernet MonitorTests
//
//  What a counter delta means: baselines, gaps, resets, clock anomalies.
//

import Foundation
import Testing
@testable import Ethernet_Monitor

@Suite("RateEstimator")
struct RateEstimatorTests {
	private let start = Date(timeIntervalSince1970: 1_700_000_000)

	private func reading(
		_ received: UInt64,
		_ sent: UInt64,
		at uptime: TimeInterval,
		wall: TimeInterval? = nil
	) -> ByteCounterReading {
		ByteCounterReading(
			counts: InterfaceByteCounts(received: received, sent: sent),
			date: start.addingTimeInterval(wall ?? uptime),
			uptime: uptime
		)
	}

	private func sample(_ result: SamplingResult?) -> CounterDelta? {
		guard case .sample(let delta) = result else {
			return nil
		}
		return delta
	}

	@Test func firstReadingIsOnlyABaseline() {
		var estimator = RateEstimator(interval: 0.5)
		#expect(estimator.consume(reading(1_000, 500, at: 0)) == .baseline)
	}

	@Test func failedReadingLeavesTheBaselineAlone() {
		var estimator = RateEstimator(interval: 0.5)
		_ = estimator.consume(reading(0, 0, at: 0))
		#expect(estimator.consume(nil) == nil)

		let delta = sample(estimator.consume(reading(1_000, 500, at: 1)))
		#expect(delta?.elapsed == 1)
		#expect(delta?.downloadRate == 1_000)
		#expect(delta?.uploadRate == 500)
	}

	@Test func rateDividesByMeasuredElapsed() {
		var estimator = RateEstimator(interval: 0.5)
		_ = estimator.consume(reading(0, 0, at: 0))

		let delta = sample(estimator.consume(reading(2_000, 1_000, at: 2)))
		#expect(delta?.downloadRate == 1_000)
		#expect(delta?.uploadRate == 500)
	}

	@Test func zeroDeltaIsAZeroRateNotAGap() {
		var estimator = RateEstimator(interval: 0.5)
		_ = estimator.consume(reading(5_000, 2_500, at: 0))

		let delta = sample(estimator.consume(reading(5_000, 2_500, at: 0.5)))
		#expect(delta?.downloaded == 0)
		#expect(delta?.downloadRate == 0)
		#expect(delta?.uploadRate == 0)
	}

	@Test func longGapKeepsTotalsButDropsRates() {
		var estimator = RateEstimator(interval: 0.5)
		_ = estimator.consume(reading(0, 0, at: 0))

		let delta = sample(estimator.consume(reading(9_000, 4_000, at: 30)))
		#expect(delta?.downloaded == 9_000)
		#expect(delta?.uploaded == 4_000)
		#expect(delta?.downloadRate == nil)
		#expect(delta?.uploadRate == nil)
	}

	@Test func gapWindowHasAFloor() {
		var estimator = RateEstimator(interval: 0.25) // 3 × 0.25 = 0.75, floor is 2.
		_ = estimator.consume(reading(0, 0, at: 0))

		let delta = sample(estimator.consume(reading(1_000, 0, at: 1.5)))
		#expect(delta?.downloadRate == 1_000 / 1.5)
	}

	@Test func stalledMonotonicClockIsAGap() {
		var estimator = RateEstimator(interval: 0.5)
		_ = estimator.consume(reading(0, 0, at: 100))

		let delta = sample(estimator.consume(reading(9_000, 4_000, at: 100, wall: 7_200)))
		#expect(delta?.downloadRate == nil)
	}

	@Test func wallClockJumpIsAGap() {
		var estimator = RateEstimator(interval: 60)
		_ = estimator.consume(reading(0, 0, at: 0))

		let delta = sample(
			estimator.consume(reading(1_000, 500, at: 60, wall: 7_200))
		)
		#expect(delta?.downloadRate == nil)
	}

	@Test func counterResetRebaselinesWithoutATotal() {
		var estimator = RateEstimator(interval: 0.5)
		_ = estimator.consume(reading(9_000_000, 4_000_000, at: 0))

		#expect(estimator.consume(reading(0, 0, at: 0.5)) == .baseline)

		let delta = sample(estimator.consume(reading(1_000, 500, at: 1)))
		#expect(delta?.downloaded == 1_000)
		#expect(delta?.downloadRate == 2_000)
	}

	@Test func resetForgetsTheBaseline() {
		var estimator = RateEstimator(interval: 0.5)
		_ = estimator.consume(reading(0, 0, at: 0))
		estimator.reset()

		#expect(estimator.consume(reading(1_000_000, 0, at: 600)) == .baseline)
	}
}
