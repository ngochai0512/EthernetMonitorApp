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
		let out = await runner.run("/usr/sbin/networksetup", args: ["-getmedia", "en0"])
		#expect(out == "stubbed")
		#expect(capture.path == "/usr/sbin/networksetup")
		#expect(capture.args == ["-getmedia", "en0"])
	}

	@Test @MainActor func systemRunnerEchoesStdout() async {
		let runner = SystemProcessRunner(timeout: 5)
		let out = await runner.run("/bin/echo", args: ["hello"])
		#expect(out.trimmingCharacters(in: .whitespacesAndNewlines) == "hello")
	}

	@Test @MainActor func systemRunnerMissingBinaryYieldsEmpty() async {
		let runner = SystemProcessRunner(timeout: 2)
		#expect(await runner.run("/nonexistent/binary-xyz", args: []) == "")
	}

	@Test @MainActor func systemRunnerNonZeroExitYieldsEmpty() async {
		let runner = SystemProcessRunner(timeout: 2)
		#expect(await runner.run("/usr/bin/false", args: []) == "")
	}
}
