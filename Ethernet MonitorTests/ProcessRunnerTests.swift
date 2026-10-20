//
//  ProcessRunnerTests.swift
//  Ethernet MonitorTests
//
//  Stub capture plus real echo, failure, and missing-binary cases.
//

import Foundation
import Testing
@testable import Ethernet_Monitor

@Suite("ProcessRunner")
struct ProcessRunnerTests {
	@Test func mockReturnsStubAndCapturesArgs() async {
		final class Capture: @unchecked Sendable {
			var path = ""
			var args: [String] = []
		}
		let capture = Capture()
		let runner = MockProcessRunner { path, args in
			capture.path = path
			capture.args = args
			return "stubbed"
		}
		let result = await runner.run("/usr/sbin/networksetup", args: ["-getmedia", "en0"])
		#expect(result.output == "stubbed")
		#expect(result.exitCode == 0)
		#expect(!result.didTimeOut)
		#expect(result.succeeded)
		#expect(capture.path == "/usr/sbin/networksetup")
		#expect(capture.args == ["-getmedia", "en0"])
	}

	@Test @MainActor func systemRunnerEchoesStdout() async {
		let runner = SystemProcessRunner(timeout: 5)
		let result = await runner.run("/bin/echo", args: ["hello"])
		#expect(result.output.trimmingCharacters(in: .whitespacesAndNewlines) == "hello")
		#expect(result.succeeded)
	}

	@Test @MainActor func systemRunnerMissingBinaryReportsFailure() async {
		let runner = SystemProcessRunner(timeout: 2)
		let result = await runner.run("/nonexistent/binary-xyz", args: [])
		#expect(result.output == "")
		#expect(result.exitCode != 0)
		#expect(!result.succeeded)
	}

	@Test @MainActor func systemRunnerNonZeroExitReportsFailure() async {
		let runner = SystemProcessRunner(timeout: 2)
		let result = await runner.run("/usr/bin/false", args: [])
		#expect(result.output == "")
		#expect(result.exitCode != 0)
		#expect(!result.succeeded)
	}

	@Test @MainActor func systemRunnerKeepsStdoutOnFailure() async {
		let runner = SystemProcessRunner(timeout: 2)
		let result = await runner.run("/bin/sh", args: ["-c", "printf boom; exit 3"])
		#expect(result.output == "boom")
		#expect(result.exitCode == 3)
		#expect(!result.succeeded)
	}
}
