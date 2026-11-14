//
//  HandoffState.swift
//  Ethernet Monitor
//
//  Observable Wi-Fi hand-off state and its lifecycle hooks.
//

import AppKit
import Foundation
import Observation

@Observable
@MainActor
final class HandoffState {
	private let handoff: EthernetWiFiHandoff
	private let settings: AppSettingsProviding
	@ObservationIgnored private var terminateObserver: NSObjectProtocol?

	/// Set when the hand-off could not do what it tried to do.
	var message: String?

	init(handoff: EthernetWiFiHandoff, settings: AppSettingsProviding) {
		self.handoff = handoff
		self.settings = settings
		message = handoff.lastFailure
		terminateObserver = NotificationCenter.default.addObserver(
			forName: NSApplication.willTerminateNotification,
			object: nil,
			queue: nil
		) { [weak self] _ in
			MainActor.assumeIsolated {
				self?.prepareForTermination()
			}
		}
	}

	deinit {
		if let terminateObserver {
			NotificationCenter.default.removeObserver(terminateObserver)
		}
	}

	func linkDidChange(isConnected: Bool, isEthernet: Bool) async {
		await handoff.linkDidChange(isConnected: isConnected, isEthernet: isEthernet)
		sync()
	}

	/// Puts Wi-Fi back when the hand-off is switched off; when switched on,
	/// applies it to the current link right away, so enabling it while already
	/// docked works without waiting for the next plug event.
	func settingChanged(isConnected: Bool, isEthernet: Bool) async {
		if settings.disableWiFiOnEthernet {
			await handoff.linkDidChange(isConnected: isConnected, isEthernet: isEthernet)
		} else {
			await handoff.restoreIfNeeded()
		}
		sync()
	}

	/// Last-resort cleanup before the process exits; no async work can finish.
	func prepareForTermination() {
		handoff.restoreSynchronouslyIfNeeded()
		sync()
	}

	private func sync() {
		message = handoff.lastFailure
	}
}
