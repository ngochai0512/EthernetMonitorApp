//
//  ProcessRunner.swift
//  Ethernet Monitor
//
//  Created by Refactor on 17/9/26.
//

import Foundation

protocol ProcessRunning: Sendable {
	func run(_ executablePath: String, args: [String]) async -> String
}

struct SystemProcessRunner: ProcessRunning {
	let timeout: TimeInterval

	// Stateless + Sendable: constructible from any isolation domain.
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
			DispatchQueue.global().asyncAfter(deadline: .now() + timeout) {
				if process.isRunning {
					process.terminate()
				}
			}
			// drain stdout BEFORE waiting, so a full pipe can't deadlock
			let data = try pipe.fileHandleForReading.readToEnd() ?? Data()
			process.waitUntilExit()

			guard process.terminationStatus == 0 else { return "" }
			return String(data: data, encoding: .utf8) ?? ""
		} catch {
			return ""
		}
	}
}

// For tests / previews
struct MockProcessRunner: ProcessRunning {
	let stub: @Sendable (String, [String]) -> String

	func run(_ executablePath: String, args: [String]) async -> String {
		stub(executablePath, args)
	}
}
