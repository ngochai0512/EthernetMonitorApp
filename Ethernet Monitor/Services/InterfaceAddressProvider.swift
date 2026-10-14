//
//  InterfaceAddressProvider.swift
//  Ethernet Monitor
//
//  getifaddrs-based IPv4/IPv6 lookup per interface.
//

import Foundation

protocol InterfaceAddressProviding: Sendable {
	func ipAddress(for interface: String) async -> (ipv4: String?, ipv6: String?)
}

struct SystemInterfaceAddressProvider: InterfaceAddressProviding {
	// getifaddrs blocks, so the walk runs off the main actor.
	nonisolated func ipAddress(for iface: String) async -> (ipv4: String?, ipv6: String?) {
		await Task.detached(priority: .utility) {
			Self.ipAddress(for: iface)
		}.value
	}

	nonisolated static func ipAddress(for iface: String) -> (ipv4: String?, ipv6: String?) {
		var ifaddrPtr: UnsafeMutablePointer<ifaddrs>?
		guard getifaddrs(&ifaddrPtr) == 0, let firstAddr = ifaddrPtr else {
			return (nil, nil)
		}
		defer { freeifaddrs(ifaddrPtr) }

		var ipv4: String?
		var ipv6: String?
		var ptr: UnsafeMutablePointer<ifaddrs>? = firstAddr
		while let current = ptr {
			defer { ptr = current.pointee.ifa_next }
			let ifa = current.pointee
			guard let sa = ifa.ifa_addr,
				  String(cString: ifa.ifa_name) == iface else { continue }

			switch Int32(sa.pointee.sa_family) {
			case AF_INET:
				if ipv4 == nil {
					ipv4 = numericAddress(sa)
				}
			case AF_INET6:
				let addr = numericAddress(sa).replacingOccurrences(of: "%\(iface)", with: "")
				let hasOnlyLinkLocal = ipv6?.hasPrefix("fe80") ?? true
				if ipv6 == nil || (hasOnlyLinkLocal && !addr.hasPrefix("fe80")) {
					ipv6 = addr
				}
			default: break // Skip AF_LINK rows (link-layer, not IP).
			}
		}
		return (ipv4, ipv6)
	}

	nonisolated private static func numericAddress(_ sa: UnsafeMutablePointer<sockaddr>) -> String {
		var host = [CChar](repeating: 0, count: Int(NI_MAXHOST))
		guard getnameinfo(sa, socklen_t(sa.pointee.sa_len),
						  &host, socklen_t(host.count),
						  nil, 0, NI_NUMERICHOST) == 0 else { return "" }
		return String(cString: host)
	}
}

struct MockInterfaceAddressProvider: InterfaceAddressProviding {
	let ipv4: String?
	let ipv6: String?
	func ipAddress(for interface: String) async -> (ipv4: String?, ipv6: String?) { (ipv4, ipv6) }
}
