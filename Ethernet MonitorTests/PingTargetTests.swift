//
//  PingTargetTests.swift
//  Ethernet MonitorTests
//
//  Ping address validation and gateway fallback.
//

import Foundation
import Testing
@testable import Ethernet_Monitor

@Suite("Ping Target")
struct PingTargetTests {
	@Test func emptySettingUsesGateway() {
		#expect(PingTarget.resolve(configured: "", gateway: "192.168.1.1") == .gateway("192.168.1.1"))
	}

	@Test func whitespaceIsTreatedAsEmpty() {
		#expect(PingTarget.resolve(configured: "   ", gateway: "192.168.1.1") == .gateway("192.168.1.1"))
	}

	@Test func customHostWinsOverGateway() {
		#expect(PingTarget.resolve(configured: "1.1.1.1", gateway: "192.168.1.1") == .custom("1.1.1.1"))
	}

	@Test func customHostSurvivesWithoutGateway() {
		#expect(PingTarget.resolve(configured: "example.com", gateway: "-") == .custom("example.com"))
	}

	@Test func invalidSettingStaysInvalid() {
		#expect(PingTarget.resolve(configured: "-f", gateway: "192.168.1.1") == .invalid)
		#expect(PingTarget.resolve(configured: "bad host", gateway: "192.168.1.1") == .invalid)
	}

	@Test func missingGatewayIsUnavailable() {
		#expect(PingTarget.resolve(configured: "", gateway: "-") == .unavailable)
		#expect(PingTarget.resolve(configured: "", gateway: "") == .unavailable)
	}

	@Test func acceptsHostnamesIPv4AndIPv6() {
		#expect(PingTarget.isValid("example.com"))
		#expect(PingTarget.isValid("192.168.1.1"))
		#expect(PingTarget.isValid("2001:db8::1"))
		#expect(PingTarget.isValid("fe80::1%en0"))
	}

	@Test func rejectsOptionsAndWhitespace() {
		#expect(!PingTarget.isValid("-c"))
		#expect(!PingTarget.isValid("two words"))
		#expect(!PingTarget.isValid(""))
	}

	@Test func trimsCustomHost() {
		#expect(PingTarget.resolve(configured: " 1.1.1.1 ", gateway: "192.168.1.1") == .custom("1.1.1.1"))
	}
}
