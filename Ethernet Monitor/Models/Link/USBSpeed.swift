//
//  USBSpeed.swift
//  Ethernet Monitor
//
//  USB link speed class, as the registry reports it on a device.
//

import Foundation

/// How fast a USB device negotiated, which caps everything behind it: a gigabit
/// Ethernet adapter plugged into a USB 2.0 hub can never pass more than 480 Mbps,
/// whatever the adapter itself supports.
///
/// Raw values are the registry's own `Device Speed` codes (`kUSBDeviceSpeed*`),
/// so reading a device's speed is a straight lookup.
///
/// `nonisolated`: the project defaults to MainActor isolation, but the IORegistry
/// walk runs off the main actor, so this type must be usable there.
nonisolated enum USBSpeed: Int, Sendable {
	case low = 0
	case full = 1
	case high = 2
	case superSpeed = 3
	case superSpeedPlus = 4
	case superSpeedPlusBy2 = 5

	/// Generation, then the rate it carries — "USB 3.0 (5 Gbps)".
	var displayName: String {
		switch self {
		case .low:
			return "USB 1.1 (1.5 Mbps)"
		case .full:
			return "USB 1.1 (12 Mbps)"
		case .high:
			return "USB 2.0 (480 Mbps)"
		case .superSpeed:
			return "USB 3.0 (5 Gbps)"
		case .superSpeedPlus:
			return "USB 3.1 (10 Gbps)"
		case .superSpeedPlusBy2:
			return "USB 3.2 (20 Gbps)"
		}
	}

	var bitsPerSecond: Double {
		switch self {
		case .low:
			return 1_500_000
		case .full:
			return 12_000_000
		case .high:
			return 480_000_000
		case .superSpeed:
			return 5_000_000_000
		case .superSpeedPlus:
			return 10_000_000_000
		case .superSpeedPlusBy2:
			return 20_000_000_000
		}
	}
}
