//
//  SettingsPolicyBridge.swift
//  Ethernet Monitor
//
//  Turns UserDefaults writes into one policy change signal for the facade.
//

import Foundation

/// Which service policies a defaults write affects.
nonisolated struct SettingsPolicyChange: OptionSet, Equatable {
	let rawValue: Int

	static let sampling = SettingsPolicyChange(rawValue: 1 << 0)
	static let usage = SettingsPolicyChange(rawValue: 1 << 1)
	static let wifiHandoff = SettingsPolicyChange(rawValue: 1 << 2)
}

/// Diffs the policy keys on every defaults change, so no view has to relay them.
@MainActor
final class SettingsPolicyBridge {
	private struct Snapshot: Equatable {
		var graphInterval: TimeInterval
		var trackUsageHistory: Bool
		var usageInterval: TimeInterval
		var disableWiFiOnEthernet: Bool

		init(settings: AppSettingsProviding) {
			graphInterval = settings.graphInterval
			trackUsageHistory = settings.trackUsageHistory
			usageInterval = settings.usageInterval
			disableWiFiOnEthernet = settings.disableWiFiOnEthernet
		}
	}

	private let settings: AppSettingsProviding
	private let onChange: (SettingsPolicyChange) -> Void
	private var last: Snapshot
	private var observer: NSObjectProtocol?

	init(settings: AppSettingsProviding, onChange: @escaping (SettingsPolicyChange) -> Void) {
		self.settings = settings
		self.onChange = onChange
		self.last = Snapshot(settings: settings)
	}

	deinit {
		if let observer {
			NotificationCenter.default.removeObserver(observer)
		}
	}

	func start() {
		guard observer == nil else {
			return
		}
		observer = NotificationCenter.default.addObserver(
			forName: UserDefaults.didChangeNotification,
			object: nil,
			queue: .main
		) { [weak self] _ in
			MainActor.assumeIsolated {
				self?.defaultsDidChange()
			}
		}
	}

	/// Appearance and language writes are deliberately ignored.
	func defaultsDidChange() {
		let next = Snapshot(settings: settings)
		var change: SettingsPolicyChange = []
		if next.graphInterval != last.graphInterval {
			change.insert(.sampling)
		}
		if next.trackUsageHistory != last.trackUsageHistory
			|| next.usageInterval != last.usageInterval {
			change.insert(.usage)
		}
		if next.disableWiFiOnEthernet != last.disableWiFiOnEthernet {
			change.insert(.wifiHandoff)
		}
		guard !change.isEmpty else {
			return
		}
		last = next
		onChange(change)
	}
}
