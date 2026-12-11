//
//  PingService.swift
//  Ethernet Monitor
//
//  Short ICMP echo run via /sbin/ping, plus output parsing.
//

import Foundation

nonisolated protocol PingProviding: Sendable {
	func ping(_ host: String) async -> PingResult
}

nonisolated struct SystemPingService: PingProviding {
	static let packetCount = 3
	static let replyIntervalSeconds = 0.3
	static let replyWaitMilliseconds = 1000
	static let totalTimeoutSeconds = 4

	private let runner: ProcessRunning

	// Stateless: safe to build from any isolation domain.
	nonisolated init(runner: ProcessRunning = SystemProcessRunner()) {
		self.runner = runner
	}

	func ping(_ host: String) async -> PingResult {
		let result = await runner.run(Self.executable(for: host), args: Self.arguments(for: host))
		return Self.result(from: result)
	}

	nonisolated static func executable(for host: String) -> String {
		host.contains(":") ? "/sbin/ping6" : "/sbin/ping"
	}

	nonisolated static func arguments(for host: String) -> [String] {
		var args = [
			"-n",
			"-c", String(packetCount),
			"-i", String(replyIntervalSeconds)
		]
		// ping6 has no per-packet wait/total-timeout flags; ProcessRunner's
		// timeout bounds it instead.
		if !host.contains(":") {
			args.append(contentsOf: [
				"-W", String(replyWaitMilliseconds),
				"-t", String(totalTimeoutSeconds)
			])
		}
		args.append(host)
		return args
	}

	nonisolated static func result(from process: ProcessResult) -> PingResult {
		let times = replyTimes(in: process.output)
		let sent = transmitted(in: process.output) ?? packetCount
		let received = times.count

		let failure: PingFailure?
		if process.didTimeOut {
			failure = .timedOut
		} else if received == 0 {
			failure = process.exitCode == -1 ? .couldNotRun : .unreachable
		} else {
			failure = nil
		}

		guard let minimum = times.min(), let maximum = times.max() else {
			return PingResult(sent: sent, received: 0, failure: failure)
		}
		let average = times.reduce(0, +) / Double(times.count)
		return PingResult(
			sent: sent,
			received: received,
			minimumMilliseconds: minimum,
			averageMilliseconds: average,
			maximumMilliseconds: maximum,
			failure: failure
		)
	}

	/// Each reply carries its own round-trip time; the statistics line has no
	/// `time=` field, so it cannot be mistaken for a reply.
	private nonisolated static func replyTimes(in output: String) -> [Double] {
		output.split(separator: "\n").compactMap { line in
			guard let timeRange = line.range(of: "time=") else {
				return nil
			}
			let tail = line[timeRange.upperBound...]
			guard let unitRange = tail.range(of: " ms") else {
				return nil
			}
			return Double(tail[..<unitRange.lowerBound])
		}
	}

	/// Reads "3 packets transmitted" so an interrupted run reports its real
	/// denominator; absent output falls back to the requested count.
	private nonisolated static func transmitted(in output: String) -> Int? {
		output.split(separator: "\n").compactMap { line -> Int? in
			guard let range = line.range(of: " packets transmitted") else {
				return nil
			}
			return Int(line[..<range.lowerBound].trimmingCharacters(in: .whitespaces))
		}.first
	}
}
