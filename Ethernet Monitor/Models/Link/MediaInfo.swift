//
//  MediaInfo.swift
//  Ethernet Monitor
//
//  One networksetup -getmedia reading for an interface.
//

import Foundation

/// The negotiated link details for one interface: speed and duplex, plus the
/// hardware port the interface is presented on, which names the adapter
/// (e.g. "USB 10/100/1000 LAN") rather than the interface (`en7`).
///
/// `nonisolated`: the project defaults to MainActor isolation, but this type and
/// its `unknown` constant are used from the providers, which are nonisolated.
nonisolated struct MediaInfo: Equatable, Sendable {
	let speed: NegotiatingSpeed
	let duplex: DuplexMode
	/// Nil when networksetup reports no port, or its output can't be read.
	let hardwarePort: String?

	static let unknown = MediaInfo(speed: .unknown, duplex: .unknown, hardwarePort: nil)
}
