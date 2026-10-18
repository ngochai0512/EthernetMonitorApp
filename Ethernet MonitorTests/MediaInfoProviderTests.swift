//
//  MediaInfoProviderTests.swift
//  Ethernet MonitorTests
//
//  networksetup parsing, enum mapping, and fetch wiring.
//

import Testing
@testable import Ethernet_Monitor

@Suite("MediaInfoProvider")
@MainActor
struct MediaInfoProviderTests {
	let provider = SystemMediaInfoProvider()

	// MARK: - parse

	@Test func parsesFullDuplexGigabit() {
		let out = """
		Current Hardware Port: USB 10/100/1000 LAN
		Device: en7
		Active: 1000baseT <full-duplex, flow-control>
		"""
		let parsed = provider.parse(out)
		#expect(parsed.speed == "1000baseT")
		#expect(parsed.duplex == "full-duplex")
		#expect(parsed.hardwarePort == "USB 10/100/1000 LAN")
	}

	@Test func hardwarePortAbsentIsNil() {
		let parsed = provider.parse("Active: 1000baseT <full-duplex>")
		#expect(parsed.hardwarePort == nil)
	}

	@Test func hardwarePortLineWithoutAValueIsNil() {
		let parsed = provider.parse("Current Hardware Port:\nActive: 1000baseT <full-duplex>")
		#expect(parsed.hardwarePort == nil)
		#expect(parsed.speed == "1000baseT")
	}

	@Test func hardwarePortSurvivesUnparsableActiveLine() {
		// "autoselect" yields no speed, but the port is still known.
		let out = """
		Current Hardware Port: Thunderbolt Ethernet
		Active: autoselect
		"""
		let parsed = provider.parse(out)
		#expect(parsed.hardwarePort == "Thunderbolt Ethernet")
		#expect(parsed.speed == nil)
	}

	@Test func parsesHalfDuplexWithMultipleFlags() {
		let out = "Active: 100baseTX <half-duplex, flow-control, energy-efficient-ethernet>"
		let parsed = provider.parse(out)
		#expect(parsed.speed == "100baseTX")
		// Only the first flag is the duplex token.
		#expect(parsed.duplex == "half-duplex")
	}

	@Test func parses2500BaseTAnd10G() {
		#expect(provider.parse("Active: 2500baseT <full-duplex>").speed == "2500baseT")
		#expect(provider.parse("Active: 10Gbase-T <full-duplex>").speed == "10Gbase-T")
	}

	@Test func autoselectReturnsNil() {
		// Autoselect reports no <...> flags, so speed and duplex stay unknown.
		let parsed = provider.parse("Active: autoselect")
		#expect(parsed.speed == nil)
		#expect(parsed.duplex == nil)
	}

	@Test func noneAndErrorTextReturnsNil() {
		#expect(provider.parse("Active: none").speed == nil)
		#expect(provider.parse("Error: device not found").speed == nil)
		#expect(provider.parse("").speed == nil)
	}

	@Test func skipsNonActiveLines() {
		let out = """
		Current Hardware Port: USB 10/100/1000 LAN
		Device: en0
		Active: 1000baseT <full-duplex>
		"""
		#expect(provider.parse(out).speed == "1000baseT")
	}

	@Test func trimsWhitespace() {
		let parsed = provider.parse("   Active:    1000baseT   <full-duplex>   ")
		#expect(parsed.speed == "1000baseT")
		#expect(parsed.duplex == "full-duplex")
	}

	// MARK: - duplexEnum

	@Test(arguments: ["full-duplex", "Full-Duplex", "FULL-DUPLEX"])
	func duplexFullCaseInsensitive(_ raw: String) {
		#expect(provider.duplexEnum(from: raw) == .full)
	}

	@Test(arguments: ["half-duplex", "Half-Duplex"])
	func duplexHalfCaseInsensitive(_ raw: String) {
		#expect(provider.duplexEnum(from: raw) == .half)
	}

	@Test func duplexUnknown() {
		#expect(provider.duplexEnum(from: nil) == .unknown)
		#expect(provider.duplexEnum(from: "") == .unknown)
		#expect(provider.duplexEnum(from: "autoselect") == .unknown)
	}

	// MARK: - speedEnum

	@Test(arguments: [
		("10baseT", NegotiatingSpeed.tenBaseT),
		("100baseTX", NegotiatingSpeed.hundredBaseTX),
		("1000baseT", NegotiatingSpeed.thousandBaseT),
		("2500baseT", NegotiatingSpeed.twoPointFiveGBaseT),
		("5000baseT", NegotiatingSpeed.fiveGBaseT),
		("10Gbase-T", NegotiatingSpeed.tenGBaseT),
	] as [(String, NegotiatingSpeed)])
	func speedMapping(raw: String, expected: NegotiatingSpeed) {
		#expect(provider.speedEnum(from: raw) == expected)
	}

	@Test func speedUnknown() {
		#expect(provider.speedEnum(from: nil) == .unknown)
		#expect(provider.speedEnum(from: "") == .unknown)
		#expect(provider.speedEnum(from: "autoselect") == .unknown)
	}

	// MARK: - Fetch

	@Test @MainActor func fetchMapsOutputToEnums() async {
		let runner = MockProcessRunner { _, _ in
			"""
			Current Hardware Port: USB 10/100/1000 LAN
			Active: 1000baseT <full-duplex, flow-control>
			"""
		}
		let p = SystemMediaInfoProvider(runner: runner)
		let result = await p.fetch(interface: "en7")
		#expect(result.speed == .thousandBaseT)
		#expect(result.duplex == .full)
		#expect(result.hardwarePort == "USB 10/100/1000 LAN")
	}

	@Test @MainActor func fetchDashInterfaceShortCircuits() async {
		let called = SendableBox(false)
		let runner = MockProcessRunner { _, _ in
			called.value = true
			return "Active: 1000baseT <full-duplex>"
		}
		let p = SystemMediaInfoProvider(runner: runner)
		let result = await p.fetch(interface: "-")
		#expect(result.speed == .unknown)
		#expect(result.duplex == .unknown)
		#expect(result.hardwarePort == nil)
		#expect(!called.value)
	}

	@Test @MainActor func fetchEmptyOutputYieldsUnknown() async {
		let p = SystemMediaInfoProvider(runner: MockProcessRunner { _, _ in "" })
		let result = await p.fetch(interface: "en7")
		#expect(result.speed == .unknown)
		#expect(result.duplex == .unknown)
	}

}
