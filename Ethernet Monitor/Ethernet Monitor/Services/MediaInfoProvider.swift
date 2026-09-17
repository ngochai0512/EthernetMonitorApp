//
//  MediaInfoProvider.swift
//  Ethernet Monitor
//
//  Created by Refactor on 17/9/26.
//

import Foundation

protocol MediaInfoProviding: Sendable {
	func fetch(interface: String) async -> (speed: NegotiatingSpeed, duplex: DuplexMode)
	// Exposed for tests / pure parsing
	func parse(_ output: String) -> (speed: String?, duplex: String?)
	func duplexEnum(from raw: String?) -> DuplexMode
	func speedEnum(from raw: String?) -> NegotiatingSpeed
}

struct SystemMediaInfoProvider: MediaInfoProviding {
	private let runner: ProcessRunning

	// Stateless + Sendable: constructible from any isolation domain.
	nonisolated init(runner: ProcessRunning = SystemProcessRunner()) {
		self.runner = runner
	}

	func fetch(interface: String) async -> (speed: NegotiatingSpeed, duplex: DuplexMode) {
		guard interface != "-" else { return (.unknown, .unknown) }
		let output = await runner.run("/usr/sbin/networksetup", args: ["-getmedia", interface])
		let parsed = parse(output)
		return (speedEnum(from: parsed.speed), duplexEnum(from: parsed.duplex))
	}

	// MARK: - Parsing (extracted from NetworkMonitor)
	// Pure functions: no actor state touched.

	nonisolated func parse(_ output: String) -> (speed: String?, duplex: String?) {
		for line in output.split(separator: "\n") {
			let line = line.trimmingCharacters(in: .whitespaces)
			guard line.hasPrefix("Active:") else { continue }

			let value = line.dropFirst("Active:".count).trimmingCharacters(in: .whitespaces)

			// "autoselect" (Wi-Fi), "none", error text
			guard let open = value.firstIndex(of: "<"),
				  let close = value.firstIndex(of: ">") else {
				return (speed: nil, duplex: nil)
			}

			let speed = value[value.startIndex..<open].trimmingCharacters(in: .whitespaces)
			let flags = value[value.index(after: open)..<close] // "full-duplex, flow-control"
			let duplex = flags.split(separator: ",").first.map { $0.trimmingCharacters(in: .whitespaces) }
			
			return (speed: String(speed), duplex: duplex.map { String($0) })
		}
		return (speed: nil, duplex: nil)
	}

	nonisolated func duplexEnum(from raw: String?) -> DuplexMode {
		switch raw?.lowercased() {
		case "full-duplex":
			return .full
		case "half-duplex":
			return .half
		default:
			return .unknown
		}
	}

	nonisolated func speedEnum(from raw: String?) -> NegotiatingSpeed {
		switch raw {
		case "10baseT":
			return .tenBaseT
		case "100baseTX":
			return .hundredBaseTX
		case "1000baseT":
			return .thousandBaseT
		case "2500baseT":
			return .twoPointFiveGBaseT
		case "5000baseT":
			return .fiveGBaseT
		case "10Gbase-T":
			return .tenGBaseT
		default:
			return .unknown
		}
	}
}

struct MockMediaInfoProvider: MediaInfoProviding {
	let result: (speed: NegotiatingSpeed, duplex: DuplexMode)
	func fetch(interface: String) async -> (speed: NegotiatingSpeed, duplex: DuplexMode) { result }
	func parse(_ output: String) -> (speed: String?, duplex: String?) { (nil, nil) }
	func duplexEnum(from raw: String?) -> DuplexMode { .unknown }
	func speedEnum(from raw: String?) -> NegotiatingSpeed { .unknown }
}
