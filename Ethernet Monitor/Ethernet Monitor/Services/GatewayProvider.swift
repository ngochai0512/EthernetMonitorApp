//
//  GatewayProvider.swift
//  Ethernet Monitor

import Foundation

protocol GatewayProviding: Sendable {
	func fetch() async -> String
	func parse(_ output: String) -> String
}

struct SystemGatewayProvider: GatewayProviding {
	private let runner: ProcessRunning

	// Stateless + Sendable: constructible from any isolation domain.
	nonisolated init(runner: ProcessRunning = SystemProcessRunner()) {
		self.runner = runner
	}

	func fetch() async -> String {
		let output = await runner.run("/sbin/route", args: ["-n", "get", "default"])
		let gw = parse(output)
		return gw.isEmpty ? "-" : gw
	}

	// Pure function: no actor state touched.
	nonisolated func parse(_ output: String) -> String {
		output.split(separator: "\n")
			.map { $0.trimmingCharacters(in: .whitespaces) }
			.first { $0.hasPrefix("gateway:") }?
			.dropFirst("gateway:".count)
			.trimmingCharacters(in: .whitespaces) ?? ""
	}
}

struct MockGatewayProvider: GatewayProviding {
	let gateway: String
	func fetch() async -> String { gateway }
	func parse(_ output: String) -> String { gateway }
}
