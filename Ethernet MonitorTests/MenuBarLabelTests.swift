//
//  MenuBarLabelTests.swift
//  Ethernet MonitorTests
//
//  Menu-bar mode tokens and throughput text formatting.
//

import Testing
@testable import Ethernet_Monitor

@Suite("Menu bar label")
@MainActor
struct MenuBarLabelTests {
	private func tokens(
		mode: MenuBarMode,
		download: Double = 0,
		upload: Double = 0,
		speed: NegotiatingSpeed = .unknown,
		unit: BandwidthUnit = .bits,
		rateStyle: RateStyle = .compact,
		linkSpeedStyle: LinkSpeedStyle = .compact,
		connected: Bool = true,
		degraded: Bool = false
	) -> [MenuBarToken] {
		MenuBarLabelBuilder.tokens(
			mode: mode,
			download: download,
			upload: upload,
			speed: speed,
			unit: unit,
			rateStyle: rateStyle,
			linkSpeedStyle: linkSpeedStyle,
			isConnected: connected,
			isDegraded: degraded
		)
	}

	// MARK: - Icon mode

	@Test func iconModeCarriesState() {
		#expect(
			tokens(mode: .icon, connected: true, degraded: true)
				== [.icon(connected: true, degraded: true)]
		)
		#expect(
			tokens(mode: .icon, connected: false, degraded: false)
				== [.icon(connected: false, degraded: false)]
		)
	}

	// MARK: - Metrics mode

	@Test func metricsModeBitsCompact() {
		#expect(
			tokens(mode: .metrics, download: 125_000, upload: 0)
				== [.text("↓1M ↑—")]
		)
	}

	@Test func metricsModeShowsBothRates() {
		#expect(
			tokens(mode: .metrics, download: 125_000, upload: 25_000)
				== [.text("↓1M ↑200K")]
		)
	}

	@Test func metricsModeBytesFull() {
		#expect(
			tokens(mode: .metrics, download: 125_000, unit: .bytes, rateStyle: .full)
				== [.text("↓125.0 KB/s ↑—")]
		)
	}

	@Test func metricsModeIdleBothSides() {
		#expect(
			tokens(mode: .metrics, download: 0, upload: 0)
				== [.text("↓— ↑—")]
		)
	}

	// MARK: - Link speed mode

	@Test func linkSpeedModeStyles() {
		#expect(
			tokens(mode: .linkSpeed, speed: .thousandBaseT, linkSpeedStyle: .full)
				== [.text("1 Gbps")]
		)
		#expect(
			tokens(mode: .linkSpeed, speed: .thousandBaseT, linkSpeedStyle: .compact)
				== [.text("1G")]
		)
	}

	@Test func unknownSpeedText() {
		#expect(NegotiatingSpeed.unknown.menuBarText(style: .full) == "Unknown")
		#expect(NegotiatingSpeed.unknown.menuBarText(style: .compact) == "—")
	}

	// MARK: - Rate text

	@Test func rateTextIdleThreshold() {
		#expect(MenuBarLabelBuilder.rateText(0, unit: .bits, style: .compact) == "—")
		#expect(MenuBarLabelBuilder.rateText(125, unit: .bits, style: .compact) == "1K")
	}

	// MARK: - Mode metadata

	@Test func modeTitles() {
		#expect(MenuBarMode.allCases.count == 3)
		#expect(MenuBarMode.icon.title == "Icon")
		#expect(MenuBarMode.metrics.title == "Rates")
		#expect(MenuBarMode.linkSpeed.title == "Link speed")
	}
}
