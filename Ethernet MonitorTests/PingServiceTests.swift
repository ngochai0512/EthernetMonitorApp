//
//  PingServiceTests.swift
//  Ethernet MonitorTests
//
//  Ping argument construction, output parsing, and failure mapping.
//

import Foundation
import Testing
@testable import Ethernet_Monitor

@Suite("Ping Service")
struct PingServiceTests {
	private let successOutput = """
	PING 192.168.1.1 (192.168.1.1): 56 data bytes
	64 bytes from 192.168.1.1: icmp_seq=0 ttl=64 time=2.345 ms
	64 bytes from 192.168.1.1: icmp_seq=1 ttl=64 time=3.100 ms
	64 bytes from 192.168.1.1: icmp_seq=2 ttl=64 time=2.800 ms

	--- 192.168.1.1 ping statistics ---
	3 packets transmitted, 3 packets received, 0.0% packet loss
	round-trip min/avg/max/stddev = 2.345/2.748/3.100/0.310 ms
	"""

	@Test func requestsThreeNumericPackets() async {
		let call = SendableBox<(path: String, args: [String])?>(nil)
		let runner = MockProcessRunner { path, args in
			call.value = (path, args)
			return "irrelevant"
		}
		_ = await SystemPingService(runner: runner).ping("192.168.1.1")

		#expect(call.value?.path == "/sbin/ping")
		#expect(call.value?.args == [
			"-n",
			"-c", "3",
			"-i", "0.3",
			"-W", "1000",
			"-t", "4",
			"192.168.1.1"
		])
	}

	@Test func usePing6ForIPv6Targets() async {
		let call = SendableBox<(path: String, args: [String])?>(nil)
		let runner = MockProcessRunner { path, args in
			call.value = (path, args)
			return ""
		}
		_ = await SystemPingService(runner: runner).ping("2001:db8::1")

		#expect(call.value?.path == "/sbin/ping6")
		#expect(call.value?.args == [
			"-n",
			"-c", "3",
			"-i", "0.3",
			"2001:db8::1"
		])
	}

	@Test func parsesEveryReply() async {
		let output = successOutput
		let service = SystemPingService(runner: MockProcessRunner { _, _ in output })
		let result = await service.ping("192.168.1.1")

		#expect(result.sent == 3)
		#expect(result.received == 3)
		#expect(result.failure == nil)
		#expect(result.succeeded)
		#expect(abs((result.minimumMilliseconds ?? 0) - 2.345) < 0.0001)
		#expect(abs((result.averageMilliseconds ?? 0) - 2.7483) < 0.0001)
		#expect(abs((result.maximumMilliseconds ?? 0) - 3.1) < 0.0001)
		#expect(result.packetLoss == 0)
	}

	@Test func countsPartialLoss() async {
		let output = """
		PING 192.168.1.1 (192.168.1.1): 56 data bytes
		64 bytes from 192.168.1.1: icmp_seq=0 ttl=64 time=10.0 ms
		Request timeout for icmp_seq 1
		64 bytes from 192.168.1.1: icmp_seq=2 ttl=64 time=12.0 ms

		--- 192.168.1.1 ping statistics ---
		3 packets transmitted, 2 packets received, 33.3% packet loss
		round-trip min/avg/max/stddev = 10.000/11.000/12.000/0.816 ms
		"""
		let service = SystemPingService(runner: MockProcessRunner { _, _ in output })
		let result = await service.ping("192.168.1.1")

		#expect(result.sent == 3)
		#expect(result.received == 2)
		#expect(result.failure == nil)
		#expect(abs(result.packetLoss - (1.0 / 3.0)) < 0.0001)
		#expect(abs((result.averageMilliseconds ?? 0) - 11.0) < 0.0001)
	}

	@Test func noRepliesIsUnreachable() async {
		let output = """
		PING 192.168.1.1 (192.168.1.1): 56 data bytes

		--- 192.168.1.1 ping statistics ---
		3 packets transmitted, 0 packets received, 100.0% packet loss
		"""
		let runner = MockProcessRunner(result: { _, _ in
			ProcessResult(output: output, exitCode: 2, didTimeOut: false)
		})
		let result = await SystemPingService(runner: runner).ping("192.168.1.1")

		#expect(result.received == 0)
		#expect(result.failure == .unreachable)
		#expect(!result.succeeded)
		#expect(result.averageMilliseconds == nil)
	}

	@Test func killedRunIsATimeout() async {
		let runner = MockProcessRunner(result: { _, _ in
			ProcessResult(output: "", exitCode: 2, didTimeOut: true)
		})
		let result = await SystemPingService(runner: runner).ping("192.168.1.1")

		#expect(result.failure == .timedOut)
		#expect(!result.succeeded)
	}

	@Test func launchFailureIsCouldNotRun() async {
		let runner = MockProcessRunner(result: { _, _ in
			ProcessResult(output: "", exitCode: -1, didTimeOut: false)
		})
		let result = await SystemPingService(runner: runner).ping("192.168.1.1")

		#expect(result.failure == .couldNotRun)
		#expect(result.sent == SystemPingService.packetCount)
	}

	@Test func emptyOutputIsUnreachable() async {
		let result = await SystemPingService(runner: MockProcessRunner { _, _ in "" }).ping("192.168.1.1")

		#expect(result.received == 0)
		#expect(result.failure == .unreachable)
	}
}
