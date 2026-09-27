//
//  FormattersTests.swift
//  Ethernet MonitorTests
//
//  Display strings, units, icons, and rate-sample identity.
//

import Foundation
import Testing
@testable import Ethernet_Monitor

@Suite("Formatters & Model Display")
struct FormattersTests {
	// MARK: - bandwidthText (bytes/sec input, bits/sec text)

	@Test func bandwidthBpsRange() {
		#expect((0.0).bandwidthText == "0 bps")
		#expect((100.0).bandwidthText == "800 bps")  // 100*8
	}

	@Test func bandwidthKbpsRange() {
		// 1000 B/s = 8000 bps = 8.0 Kbps
		#expect((1000.0).bandwidthText == "8.0 Kbps")
	}

	@Test func bandwidthMbpsRange() {
		// 125_000 B/s = 1_000_000 bps = 1.0 Mbps
		#expect((125_000.0).bandwidthText == "1.0 Mbps")
	}

	@Test func bandwidthGbpsRange() {
		// 125_000_000 B/s = 1e9 bps = 1.00 Gbps
		#expect((125_000_000.0).bandwidthText == "1.00 Gbps")
	}

	// MARK: - compactBandwidthText

	@Test func compactRanges() {
		#expect((0.0).compactBandwidthText == "0b")
		#expect((100.0).compactBandwidthText == "800b")
		#expect((1000.0).compactBandwidthText == "8K")
		#expect((125_000.0).compactBandwidthText == "1M")
		#expect((125_000_000.0).compactBandwidthText == "1.0G")
	}

	// MARK: - NegotiatingSpeed

	@Test func speedDisplayAndBits() {
		#expect(NegotiatingSpeed.tenBaseT.displayNegotiatingSpeed == "10 Mbps")
		#expect(NegotiatingSpeed.hundredBaseTX.displayNegotiatingSpeed == "100 Mbps")
		#expect(NegotiatingSpeed.thousandBaseT.displayNegotiatingSpeed == "1 Gbps")
		#expect(NegotiatingSpeed.twoPointFiveGBaseT.displayNegotiatingSpeed == "2.5 Gbps")
		#expect(NegotiatingSpeed.fiveGBaseT.displayNegotiatingSpeed == "5 Gbps")
		#expect(NegotiatingSpeed.tenGBaseT.displayNegotiatingSpeed == "10 Gbps")
		#expect(NegotiatingSpeed.unknown.displayNegotiatingSpeed == "Unknown")
		#expect(NegotiatingSpeed.unknown.bitsPerSecond == 0)
		#expect(NegotiatingSpeed.thousandBaseT.bitsPerSecond == 1_000_000_000)
	}

	@Test func speedOrdering() {
		#expect(NegotiatingSpeed.tenBaseT.bitsPerSecond < NegotiatingSpeed.hundredBaseTX.bitsPerSecond)
		#expect(NegotiatingSpeed.hundredBaseTX.bitsPerSecond < NegotiatingSpeed.thousandBaseT.bitsPerSecond)
		#expect(NegotiatingSpeed.thousandBaseT.bitsPerSecond < NegotiatingSpeed.twoPointFiveGBaseT.bitsPerSecond)
	}

	// MARK: - Status / ConnectionType / Duplex

	@Test func statusDisplay() {
		#expect(Status.connected.displayStatus == "Connected")
		#expect(Status.disconnected.displayStatus == "Disconnected")
		#expect(Status.connected.statusSymbol == "checkmark.circle.fill")
		#expect(Status.disconnected.statusSymbol == "xmark.circle.fill")
	}

	@Test func connectionTypeDisplay() {
		#expect(ConnectionType.wifi.displayName == "Wi-Fi")
		#expect(ConnectionType.ethernet.displayName == "Ethernet")
		#expect(ConnectionType.cellular.displayName == "Cellular")
		#expect(ConnectionType.other.displayName == "Other")
		#expect(ConnectionType.disconnected.displayName == "Disconnected")
		#expect(ConnectionType.wifi.typeIcon == "wifi")
		#expect(ConnectionType.ethernet.typeIcon == "network")
	}

	@Test func duplexDisplay() {
		#expect(DuplexMode.full.displayDuplexMode == "Full-duplex")
		#expect(DuplexMode.half.displayDuplexMode == "Half-duplex")
		#expect(DuplexMode.unknown.displayDuplexMode == "Unknown")
	}

	// MARK: - NetworkIcon

	@Test func networkIconLabels() {
		#expect(NetworkIcon.cloud.displayLabel == "Cloud")
		#expect(NetworkIcon.device.displayLabel == "Device")
		#expect(NetworkIcon.globe.displayLabel == "Globe")
		#expect(NetworkIcon.server.displayLabel == "Server")
		#expect(NetworkIcon.cable.displayLabel == "Cable")
	}

	@Test func networkIconSystemVsAsset() {
		#expect(NetworkIcon.cable.isSystemSymbol)
		#expect(!NetworkIcon.server.isSystemSymbol)
		#expect(NetworkIcon.cable.systemName(for: true) == "cable.connector")
		#expect(NetworkIcon.cable.systemName(for: false) == "cable.connector.slash")
		#expect(NetworkIcon.server.assetName(for: true) == "server-network")
		#expect(NetworkIcon.server.assetName(for: false) == "server-network-off")
	}

	// MARK: - RateSample

	@Test func rateSampleStoresValues() {
		let d = Date()
		let s = RateSample(date: d, download: 123, upload: 456)
		#expect(s.date == d)
		#expect(s.download == 123)
		#expect(s.upload == 456)
	}

	@Test func rateSampleIdsUnique() {
		let a = RateSample(date: .now, download: 0, upload: 0)
		let b = RateSample(date: .now, download: 0, upload: 0)
		#expect(a.id != b.id)
	}

	// MARK: - RateHistory downsampling

	@Test func downsampledBoundsPointsKeepingEnds() {
		let samples = (0..<250).map { i in
			RateSample(date: Date(timeIntervalSince1970: Double(i)), download: Double(i), upload: 0)
		}
		let reduced = RateHistory.downsampled(samples, maxPoints: 120)
		#expect(reduced.count == 120)
		#expect(reduced.first?.download == 0)
		#expect(reduced.last?.download == 249)
	}

	@Test func downsampledPassthroughUnderLimit() {
		let samples = (0..<10).map { i in
			RateSample(date: Date(timeIntervalSince1970: Double(i)), download: Double(i), upload: 0)
		}
		#expect(RateHistory.downsampled(samples, maxPoints: 120).count == 10)
		#expect(RateHistory.downsampled(samples, maxPoints: 1).count == 10)
	}

	// MARK: - Settings panes

	@Test func settingsPaneMetadata() {
		#expect(SettingsPane.allCases.count == 5)
		#expect(SettingsPane.general.title == "General")
		#expect(SettingsPane.general.icon == "gearshape")
		#expect(SettingsPane.glossary.title == "Glossary")
		#expect(SettingsPane.glossary.icon == "book")
		#expect(SettingsPane.about.icon == "info.circle")
	}
}
