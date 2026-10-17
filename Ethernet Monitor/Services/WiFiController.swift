//
//  WiFiController.swift
//  Ethernet Monitor
//
//  Wi-Fi radio power control via CoreWLAN, injectable and off-main.
//

import CoreWLAN
import Foundation
import os

/// Outcome of a power change, so callers can tell "no Wi-Fi" from "failed".
enum WiFiPowerResult: Equatable {
	case changed
	case noWiFiHardware
	case failed
}

protocol WiFiControlling: Sendable {
	/// Nil when the Mac has no Wi-Fi hardware.
	func isPoweredOn() async -> Bool?
	func setPowered(_ on: Bool) async -> WiFiPowerResult
}

struct SystemWiFiController: WiFiControlling {
	/// Seam for the CoreWLAN interface lookup; nil means no Wi-Fi hardware.
	private let wifiInterface: @Sendable () -> CWInterface?
	private nonisolated let logger = Logger(subsystem: "EthernetMonitor", category: "WiFi")

	// Stateless: safe to build from any isolation domain.
	nonisolated init(wifiInterface: @escaping @Sendable () -> CWInterface? = { CWWiFiClient.shared().interface() }) {
		self.wifiInterface = wifiInterface
	}

	// CoreWLAN calls block, so they stay off the main actor.
	nonisolated func isPoweredOn() async -> Bool? {
		guard let interface = wifiInterface() else {
			return nil
		}
		return interface.powerOn()
	}

	nonisolated func setPowered(_ on: Bool) async -> WiFiPowerResult {
		guard let interface = wifiInterface() else {
			return .noWiFiHardware
		}
		do {
			try interface.setPower(on)
			return .changed
		} catch {
			// CoreWLAN errors are opaque, so log them and show plain copy.
			logger.error("Failed to set Wi-Fi power \(on, privacy: .public): \(error.localizedDescription, privacy: .public)")
			return .failed
		}
	}
}
