//
//  EthernetWiFiHandoff.swift
//  Ethernet Monitor
//
//  Turns Wi-Fi off while Ethernet carries the link, and back on when it goes.
//

import Foundation

/// Applies the Wi-Fi hand-off as the active link changes.
/// Only acts on transitions, so a manual Wi-Fi change is never fought, and
/// only ever remembers changes it made itself, so it never switches Wi-Fi on
/// behind someone who had it off already.
@MainActor
final class EthernetWiFiHandoff {
	private let wifi: WiFiControlling
	private let settings: AppSettingsProviding
	private let ownership: HandoffOwnershipStoring

	/// True while we are the ones who turned the radio off.
	private var didDisableWiFi: Bool
	/// Latest reading, so a change arriving mid-apply is not lost.
	private var pending: (isConnected: Bool, isEthernet: Bool)?
	private var isApplying = false
	/// User-facing message for a change we could not make.
	private(set) var lastFailure: String?

	init(wifi: WiFiControlling, settings: AppSettingsProviding, ownership: HandoffOwnershipStoring) {
		self.wifi = wifi
		self.settings = settings
		self.ownership = ownership
		// A previous launch may still owe the radio a restore.
		self.didDisableWiFi = ownership.hasDisabledWiFi()
	}

	/// Reports the current link; call on every path reading.
	func linkDidChange(isConnected: Bool, isEthernet: Bool) async {
		pending = (isConnected, isEthernet)
		guard !isApplying else {
			return
		}
		while let next = pending {
			pending = nil
			isApplying = true
			await apply(isConnected: next.isConnected, isEthernet: next.isEthernet)
			isApplying = false
		}
	}

	/// Puts Wi-Fi back when the feature is switched off.
	func restoreIfNeeded() async {
		guard didDisableWiFi else {
			return
		}
		await restore()
	}

	/// Termination last resort: same restore, but synchronous so it can finish.
	func restoreSynchronouslyIfNeeded() {
		guard didDisableWiFi else {
			return
		}
		applyRestoreResult(wifi.setPoweredSynchronously(true))
	}

	private func apply(isConnected: Bool, isEthernet: Bool) async {
		guard settings.disableWiFiOnEthernet else {
			return
		}
		if isConnected, isEthernet {
			guard !didDisableWiFi else {
				return
			}
			await disable()
		} else if didDisableWiFi {
			await restore()
		}
	}

	private func disable() async {
		// Only remember a change we actually made.
		guard await wifi.isPoweredOn() == true else {
			return
		}
		switch await wifi.setPowered(false) {
		case .changed:
			remember(true)
			lastFailure = nil
		case .noWiFiHardware:
			lastFailure = nil
		case .failed:
			lastFailure = "Couldn't turn Wi-Fi off. Check that Ethernet Monitor can control Wi-Fi."
		}
	}

	private func restore() async {
		applyRestoreResult(await wifi.setPowered(true))
	}

	private func applyRestoreResult(_ result: WiFiPowerResult) {
		switch result {
		case .changed, .noWiFiHardware:
			// Only forget the change once the radio is actually back.
			remember(false)
			lastFailure = nil
		case .failed:
			lastFailure = "Couldn't turn Wi-Fi back on. Switch it on from the menu bar."
		}
	}

	/// Records ownership, in memory and on disk, so a restart can still restore.
	private func remember(_ didDisable: Bool) {
		didDisableWiFi = didDisable
		ownership.setHasDisabledWiFi(didDisable)
	}
}
