//
//  NetworkInfo.swift
//  Ethernet Monitor
//
//  Moved from Models/NetworkInfo.swift — snapshot struct only, no behavior change.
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
