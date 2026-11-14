//
//  ByteCounterProvider.swift
//  Ethernet Monitor
//
//  Reads interface byte counters for both the live and usage samplers.
//

import Darwin
import Foundation

/// Counter source; the only thing in the app that talks to the kernel.
protocol InterfaceByteCountProviding: Sendable {
	/// Nil when the interface is unknown or the read failed. Never zeros:
	/// a failed read must not look like a link that went quiet.
	func counts(for interface: String) -> ByteCounterReading?
}

struct SystemInterfaceByteCountProvider: InterfaceByteCountProviding {
	// Reads if_data64 via NET_RT_IFLIST2: the 32-bit if_data behind getifaddrs
	// wraps about every 3s at 10 GbE and corrupts the rate for that tick.
	nonisolated func counts(for interfaceName: String) -> ByteCounterReading? {
		let index = if_nametoindex(interfaceName)
		guard index != 0 else {
			return nil
		}

		var mib: [Int32] = [CTL_NET, PF_ROUTE, 0, 0, NET_RT_IFLIST2, 0]
		// The interface table can grow between the size query and the read,
		// which fails with ENOMEM; retry once against the new size.
		for _ in 0..<2 {
			var length = 0
			guard sysctl(&mib, UInt32(mib.count), nil, &length, nil, 0) == 0, length > 0 else {
				return nil
			}

			var buffer = [UInt8](repeating: 0, count: length)
			var written = length
			let status = sysctl(&mib, UInt32(mib.count), &buffer, &written, nil, 0)
			if status == 0 {
				guard let counts = Self.parse(buffer, length: written, index: index) else {
					return nil
				}
				return ByteCounterReading(
					counts: counts,
					date: Date(),
					uptime: ProcessInfo.processInfo.systemUptime
				)
			}
			guard errno == ENOMEM else {
				return nil
			}
		}
		return nil
	}

	/// Walks the RTM_IFINFO2 records until the one for `index`.
	nonisolated static func parse(_ buffer: [UInt8], length: Int, index: UInt32) -> InterfaceByteCounts? {
		buffer.withUnsafeBytes { raw in
			var offset = 0
			while offset + MemoryLayout<if_msghdr>.size <= length {
				let header = raw.loadUnaligned(fromByteOffset: offset, as: if_msghdr.self)
				guard header.ifm_msglen > 0 else {
					return nil
				}
				if Int32(header.ifm_type) == RTM_IFINFO2 {
					let message = raw.loadUnaligned(fromByteOffset: offset, as: if_msghdr2.self)
					if UInt32(message.ifm_index) == index {
						return InterfaceByteCounts(
							received: message.ifm_data.ifi_ibytes,
							sent: message.ifm_data.ifi_obytes
						)
					}
				}
				offset += Int(header.ifm_msglen)
			}
			return nil
		}
	}
}
