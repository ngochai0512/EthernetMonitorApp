//
//  NetworkInfo.swift
//  Ethernet Monitor
//
//  Point-in-time snapshot of link state for display and tests.
//

import Foundation

struct NetworkInfo {
	var connectionType: ConnectionType
	var isConnected: Status

	var ipv4Address: String
	var ipv6Address: String

	var gateway: String

	var uploadBytes: Double
	var downloadBytes: Double

	var duplexMode: DuplexMode
	var negotiatedSpeed: NegotiatingSpeed
}
