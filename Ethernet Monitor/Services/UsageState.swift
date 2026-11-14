//
//  UsageState.swift
//  Ethernet Monitor
//
//  Observable usage recap state and its tracking policy.
//

import Foundation
import Observation

@Observable
@MainActor
final class UsageState {
	private let recorder: any UsageTracking
	private let settings: AppSettingsProviding

	@ObservationIgnored private var isConnected = false

	var history = UsageHistory()

	init(recorder: any UsageTracking, settings: AppSettingsProviding) {
		self.recorder = recorder
		self.settings = settings
		// Same mirroring contract as traffic; the recorder fires on the main run loop.
		recorder.onChange = { [weak self] in
			guard let self else {
				return
			}
			MainActor.assumeIsolated {
				self.sync()
			}
		}
		history = recorder.history
	}

	var isTrackingUsage: Bool {
		recorder.isRunning
	}

	func load() async {
		await recorder.load()
	}

	func setConnected(_ connected: Bool) {
		isConnected = connected
		applyPolicy()
	}

	func setInterface(_ name: String) {
		recorder.setInterface(name)
	}

	/// The tracking toggle or interval changed; apply it without waiting for a link event.
	func policyChanged() {
		applyPolicy()
	}

	func clear() {
		recorder.clear()
		sync()
	}

	/// History sampling is independent of visibility: it runs whenever the
	/// link is up and the user has left tracking on.
	private func applyPolicy() {
		let shouldTrack = settings.trackUsageHistory && isConnected
		if shouldTrack {
			recorder.start(interval: settings.usageInterval)
		} else {
			recorder.stop(flush: true)
		}
	}

	private func sync() {
		history = recorder.history
	}
}
