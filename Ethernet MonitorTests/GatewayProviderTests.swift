//
//  GatewayProviderTests.swift
//  Ethernet MonitorTests
//
//  route output parsing and fetch wiring.
//

import Testing
@testable import Ethernet_Monitor

@Suite("GatewayProvider")
@MainActor
struct GatewayProviderTests {
	let provider = SystemGatewayProvider()

	@Test func parsesGatewayLine() {
		let out = """
		route to: default
		destination: default
		gateway: 192.168.1.1
		interface: en0
		"""
		#expect(provider.parse(out) == "192.168.1.1")
	}

	@Test func trimsLeadingWhitespace() {
		#expect(provider.parse("   gateway:    10.0.0.1   ") == "10.0.0.1")
	}

	@Test func missingGatewayReturnsEmpty() {
		#expect(provider.parse("route to: default\ninterface: en0\n") == "")
		#expect(provider.parse("") == "")
	}

	@Test func ignoresSimilarPrefixes() {
		// Only the exact "gateway:" prefix matches.
		let out = "gateways: 1.2.3.4\ngateway: 9.9.9.9"
		#expect(provider.parse(out) == "9.9.9.9")
	}

	@Test @MainActor func fetchReturnsParsedGateway() async {
		let p = SystemGatewayProvider(runner: MockProcessRunner { _, args in
			#expect(args == ["-n", "get", "default"])
			return "gateway: 192.168.50.1\n"
		})
		#expect(await p.fetch() == "192.168.50.1")
	}

	@Test @MainActor func fetchEmptyOutputYieldsDash() async {
		let p = SystemGatewayProvider(runner: MockProcessRunner { _, _ in "" })
		#expect(await p.fetch() == "-")
	}

	@Test @MainActor func fetchUsesRouteBinary() async {
		let seenPath = SendableBox("")
		let p = SystemGatewayProvider(runner: MockProcessRunner { path, _ in
			seenPath.value = path
			return "gateway: 1.1.1.1"
		})
		_ = await p.fetch()
		#expect(seenPath.value == "/sbin/route")
	}

	@Test func mockProviderPassthrough() async {
		let p = MockGatewayProvider(gateway: "10.1.2.1")
		#expect(await p.fetch() == "10.1.2.1")
		#expect(p.parse("anything") == "10.1.2.1")
	}
}
