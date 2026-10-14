//
//  ProcessRunner.swift
//  Ethernet Monitor
//
//  Runs helper binaries (networksetup, route) off-main with a timeout.
//

import Foundation
import os

protocol ProcessRunning: Sendable {
	func run(_ executablePath: String, args: [String]) async -> String
}

struct SystemProcessRunner: ProcessRunning {
	let timeout: TimeInterval
	private nonisolated let logger = Logger(subsystem: "EthernetMonitor", category: "ProcessRunner")

	// Stateless: safe to build from any isolation domain.
	nonisolated init(timeout: TimeInterval = 5) {
		self.timeout = timeout
	}

	func run(_ executablePath: String, args: [String]) async -> String {
		await Task.detached(priority: .utility) {
			runSync(executablePath, args: args, timeout: timeout)
		}.value
	}

	private nonisolated func runSync(_ executablePath: String, args: [String], timeout: TimeInterval) -> String {
		let process = Process()
		let pipe = Pipe()

		process.executableURL = URL(filePath: executablePath)
		process.arguments = args
		process.standardOutput = pipe
		process.standardError = FileHandle.nullDevice

		do {
			try process.run()
			let killer = DispatchWorkItem {
				if process.isRunning {
					process.terminate()
				}
			}
			DispatchQueue.global().asyncAfter(deadline: .now() + timeout, execute: killer)

			// Drain stdout first: a full pipe would deadlock waitUntilExit.
			let data = try pipe.fileHandleForReading.readToEnd() ?? Data()
			process.waitUntilExit()
			killer.cancel()

			guard process.terminationStatus == 0 else {
				logger.error("\(executablePath, privacy: .public) \(args.joined(separator: " "), privacy: .public) exited with status \(process.terminationStatus, privacy: .public)")
				return ""
			}
			return String(data: data, encoding: .utf8) ?? ""
		} catch {
			// Launch failed (missing binary, permissions); callers treat it as no output.
			logger.error("Failed to launch \(executablePath, privacy: .public): \(error.localizedDescription, privacy: .public)")
			return ""
		}
	}
}

// Injected stub for tests and previews.
struct MockProcessRunner: ProcessRunning {
	let stub: @Sendable (String, [String]) -> String

	func run(_ executablePath: String, args: [String]) async -> String {
		stub(executablePath, args)
	}
}
