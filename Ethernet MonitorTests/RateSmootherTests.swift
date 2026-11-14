//
//  RateSmootherTests.swift
//  Ethernet MonitorTests
//
//  The displayed rate: windowed mean, decay to idle, and reset.
//

import Foundation
import Testing
@testable import Ethernet_Monitor

@Suite("RateSmoother")
struct RateSmootherTests {
	private let start = Date(timeIntervalSince1970: 1_700_000_000)

	private func date(_ offset: TimeInterval) -> Date {
		start.addingTimeInterval(offset)
	}

	@Test func emptyWindowIsZero() {
		let smoother = RateSmoother(interval: 0.5)
		#expect(smoother.display(at: start) == .zero)
	}

	@Test func singleSampleIsShownAsIs() {
		var smoother = RateSmoother(interval: 0.5)
		smoother.add(download: 1_000, upload: 500, at: start)

		#expect(smoother.display(at: start) == DisplayRates(download: 1_000, upload: 500))
	}

	@Test func meanCoversTheLastTwoIntervals() {
		var smoother = RateSmoother(interval: 0.5) // 1s window.
		smoother.add(download: 1_000, upload: 0, at: date(0))
		smoother.add(download: 0, upload: 0, at: date(0.5))

		let display = smoother.display(at: date(0.5))
		#expect(display.download == 500)
	}

	@Test func oldSamplesFallOutOfTheWindow() {
		var smoother = RateSmoother(interval: 0.5)
		smoother.add(download: 1_000, upload: 1_000, at: date(0))

		let display = smoother.display(at: date(1.5))
		#expect(display == .zero)
	}

	@Test func newerSamplesReplaceOldOnes() {
		var smoother = RateSmoother(interval: 0.5)
		smoother.add(download: 1_000, upload: 0, at: date(0))
		smoother.add(download: 300, upload: 0, at: date(1.0))
		smoother.add(download: 300, upload: 0, at: date(1.5))

		let display = smoother.display(at: date(1.5))
		#expect(display.download == 300)
	}

	@Test func clearDropsEverything() {
		var smoother = RateSmoother(interval: 0.5)
		smoother.add(download: 1_000, upload: 500, at: start)
		smoother.clear()

		#expect(smoother.display(at: start) == .zero)
	}

	@Test func windowGrowsWithTheInterval() {
		var smoother = RateSmoother(interval: 2) // 4s window.
		smoother.add(download: 1_000, upload: 0, at: date(0))

		#expect(smoother.display(at: date(3.5)).download == 1_000)
		#expect(smoother.display(at: date(5)).download == 0)
	}
}
