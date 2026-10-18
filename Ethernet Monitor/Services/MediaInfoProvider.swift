//
//  MediaInfoProvider.swift
//  Ethernet Monitor
//
//  networksetup media info: fetch, parse, and enum mapping.
//

import Foundation

protocol MediaInfoProviding: Sendable {
	func fetch(interface: String) async -> MediaInfo
	// Pure helpers, exposed for tests.
	func parse(_ output: String) -> (speed: String?, duplex: String?, hardwarePort: String?)
	func duplexEnum(from raw: String?) -> DuplexMode
	func speedEnum(from raw: String?) -> NegotiatingSpeed
}

struct SystemMediaInfoProvider: MediaInfoProviding {
	private let runner: ProcessRunning

	// Stateless: safe to build from any isolation domain.
	nonisolated init(runner: ProcessRunning = SystemProcessRunner()) {
		self.runner = runner
	}

	func fetch(interface: String) async -> MediaInfo {
		guard interface != "-" else { return .unknown }
		let output = await runner.run("/usr/sbin/networksetup", args: ["-getmedia", interface])
		let parsed = parse(output)
		return MediaInfo(
			speed: speedEnum(from: parsed.speed),
			duplex: duplexEnum(from: parsed.duplex),
			hardwarePort: parsed.hardwarePort
		)
	}

	// MARK: - Pure parsing (no actor state)

	nonisolated func parse(_ output: String) -> (speed: String?, duplex: String?, hardwarePort: String?) {
		var hardwarePort: String?

		for line in output.split(separator: "\n") {
			let line = line.trimmingCharacters(in: .whitespaces)

			// Reports the port the NIC is presented on, e.g. "USB 10/100/1000 LAN".
			if line.hasPrefix("Current Hardware Port:") {
				let port = line.dropFirst("Current Hardware Port:".count).trimmingCharacters(in: .whitespaces)
				hardwarePort = port.isEmpty ? nil : port
				continue
			}

			guard line.hasPrefix("Active:") else { continue }

			let value = line.dropFirst("Active:".count).trimmingCharacters(in: .whitespaces)

			// No <flags>: "autoselect", "none", or error text.
		guard let open = value.firstIndex(of: "<"),
				  let close = value.firstIndex(of: ">") else {
				return (speed: nil, duplex: nil, hardwarePort: hardwarePort)
			}

			let speed = value[value.startIndex..<open].trimmingCharacters(in: .whitespaces)
			let flags = value[value.index(after: open)..<close] // e.g. "full-duplex, flow-control"
			let duplex = flags.split(separator: ",").first.map { $0.trimmingCharacters(in: .whitespaces) }
			
			return (speed: String(speed), duplex: duplex.map { String($0) }, hardwarePort: hardwarePort)
		}
		return (speed: nil, duplex: nil, hardwarePort: hardwarePort)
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
	let result: MediaInfo

	init(speed: NegotiatingSpeed = .unknown, duplex: DuplexMode = .unknown, hardwarePort: String? = nil) {
		result = MediaInfo(speed: speed, duplex: duplex, hardwarePort: hardwarePort)
	}

	func fetch(interface: String) async -> MediaInfo { result }
	func parse(_ output: String) -> (speed: String?, duplex: String?, hardwarePort: String?) { (nil, nil, nil) }
	func duplexEnum(from raw: String?) -> DuplexMode { .unknown }
	func speedEnum(from raw: String?) -> NegotiatingSpeed { .unknown }
}
