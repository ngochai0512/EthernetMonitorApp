//
//  ProcessRunner.swift
//  Ethernet Monitor
//
//  Runs helper binaries (networksetup, route) off-main with a timeout.
//

import Foundation
import os

protocol ProcessRunning: Sendable {
	func run(_ executablePath: String, args: [String]) async -> ProcessResult
}

/// What a helper process produced, including how it ended.
nonisolated struct ProcessResult: Equatable, Sendable {
	let output: String
	let exitCode: Int32
	let didTimeOut: Bool

	var succeeded: Bool {
		exitCode == 0 && !didTimeOut
	}
}

struct SystemProcessRunner: ProcessRunning {
	let timeout: TimeInterval
	private nonisolated let logger = Logger(subsystem: "EthernetMonitor", category: "ProcessRunner")

	// Stateless: safe to build from any isolation domain.
	nonisolated init(timeout: TimeInterval = 5) {
		self.timeout = timeout
	}

	func run(_ executablePath: String, args: [String]) async -> ProcessResult {
		await Task.detached(priority: .utility) {
			runSync(executablePath, args: args, timeout: timeout)
		}.value
	}

	private nonisolated func runSync(_ executablePath: String, args: [String], timeout: TimeInterval) -> ProcessResult {
		let process = Process()
		let pipe = Pipe()
		let timedOut = TimeoutFlag()

		process.executableURL = URL(filePath: executablePath)
		process.arguments = args
		process.standardOutput = pipe
		process.standardError = FileHandle.nullDevice

		do {
			try process.run()
			let killer = DispatchWorkItem {
				if process.isRunning {
					timedOut.mark()
					process.terminate()
				}
			}
			DispatchQueue.global().asyncAfter(deadline: .now() + timeout, execute: killer)

			// Drain stdout first: a full pipe would deadlock waitUntilExit.
			let data = try pipe.fileHandleForReading.readToEnd() ?? Data()
			process.waitUntilExit()
			killer.cancel()

			if process.terminationStatus != 0 {
				logger.error("\(executablePath, privacy: .public) \(args.joined(separator: " "), privacy: .public) exited with status \(process.terminationStatus, privacy: .public)")
			}
			return ProcessResult(
				output: String(data: data, encoding: .utf8) ?? "",
				exitCode: process.terminationStatus,
				didTimeOut: timedOut.isSet
			)
		} catch {
			// Launch failed (missing binary, permissions); the exit code is synthetic.
			logger.error("Failed to launch \(executablePath, privacy: .public): \(error.localizedDescription, privacy: .public)")
			return ProcessResult(output: "", exitCode: -1, didTimeOut: false)
		}
	}
}

/// Set by the timeout work item and read once the process has exited.
private nonisolated final class TimeoutFlag: @unchecked Sendable {
	private let lock = NSLock()
	private var value = false

	func mark() {
		lock.withLock {
			value = true
		}
	}

	var isSet: Bool {
		lock.withLock {
			value
		}
	}
}
