//
//  MenuBarLabelView.swift
//  Ethernet Monitor
//
//  Menu-bar label for the three modes: icon, down/up rates, or link speed.
//

import SwiftUI

/// One rendered piece of the menu-bar label; pure output of the builder.
enum MenuBarToken: Equatable {
	case icon(connected: Bool, degraded: Bool)
	case text(String)
}

/// Builds menu-bar tokens from the selected mode and live values, no view state.
enum MenuBarLabelBuilder {
	static func tokens(
		mode: MenuBarMode,
		download: Double,
		upload: Double,
		speed: NegotiatingSpeed,
		unit: BandwidthUnit,
		rateStyle: RateStyle,
		linkSpeedStyle: LinkSpeedStyle,
		isConnected: Bool,
		isDegraded: Bool
	) -> [MenuBarToken] {
		switch mode {
		case .icon:
			return [.icon(connected: isConnected, degraded: isDegraded)]
		case .metrics:
			// One text token so the menu-bar item sizes to the whole readout
			// and never clips the upload half.
			let down = rateText(download, unit: unit, style: rateStyle)
			let up = rateText(upload, unit: unit, style: rateStyle)
			return [.text("↓\(down) ↑\(up)")]
		case .linkSpeed:
			return [.text(speed.menuBarText(style: linkSpeedStyle))]
		}
	}

	/// Below 1 kbps reads as idle; matches the pre-composer label.
	static func rateText(_ bytesPerSecond: Double, unit: BandwidthUnit, style: RateStyle) -> String {
		guard bytesPerSecond * 8 >= 1_000 else {
			return Strings.placeholder
		}
		return BandwidthFormatter.text(bytesPerSecond: bytesPerSecond, unit: unit, style: style)
	}
}

/// Renders tokens; shared by the live label and the Settings preview.
struct MenuBarTokensView: View {
	let tokens: [MenuBarToken]
	let networkIcon: NetworkIcon

	var body: some View {
		HStack(spacing: 4) {
			ForEach(Array(tokens.enumerated()), id: \.offset) { _, token in
				switch token {
				case .icon(let connected, let degraded):
					HStack(spacing: 1) {
						networkIcon.image(for: connected)
							.resizable()
							.aspectRatio(contentMode: .fit)
							.frame(width: 16, height: 16)
						if degraded {
							Image(systemName: "exclamationmark.triangle.fill")
								.font(.system(size: 8))
								.foregroundStyle(.orange)
								.accessibilityLabel(Strings.linkDegraded)
						}
					}
				case .text(let string):
					Text(string)
						.font(.system(size: 12))
						.monospacedDigit()
						.lineLimit(1)
				}
			}
		}
		// Let the menu-bar item use the full ideal width instead of clipping.
		.fixedSize(horizontal: true, vertical: false)
		.transaction { $0.animation = nil }
	}
}

/// Live menu-bar label; owns the rate-smoothing state the app label once had.
struct MenuBarLabelView: View {
	let monitor: NetworkMonitor

	@AppStorage(AppStorageKeys.menuBarMode) private var modeRaw = AppSettingsDefaults.menuBarMode.rawValue
	@AppStorage(AppStorageKeys.networkIcon) private var networkIconRaw = AppSettingsDefaults.networkIcon.rawValue
	@AppStorage(AppStorageKeys.rateStyle) private var rateStyleRaw = AppSettingsDefaults.rateStyle.rawValue
	@AppStorage(AppStorageKeys.linkSpeedStyle) private var linkSpeedStyleRaw = AppSettingsDefaults.linkSpeedStyle.rawValue
	@AppStorage(AppStorageKeys.bandwidthUnit) private var bandwidthUnitRaw = AppSettingsDefaults.bandwidthUnit.rawValue

	@State private var shownDown: Double = 0
	@State private var shownUp: Double = 0
	@State private var lastNonZero: Date = .distantPast
	@State private var lastCommit: Date = .distantPast

	private var mode: MenuBarMode {
		MenuBarMode(rawValue: modeRaw) ?? AppSettingsDefaults.menuBarMode
	}

	private var unit: BandwidthUnit {
		BandwidthUnit(rawValue: bandwidthUnitRaw) ?? AppSettingsDefaults.bandwidthUnit
	}

	private var rateStyle: RateStyle {
		RateStyle(rawValue: rateStyleRaw) ?? AppSettingsDefaults.rateStyle
	}

	private var linkSpeedStyle: LinkSpeedStyle {
		LinkSpeedStyle(rawValue: linkSpeedStyleRaw) ?? AppSettingsDefaults.linkSpeedStyle
	}

	private var icon: NetworkIcon {
		NetworkIcon(rawValue: networkIconRaw) ?? AppSettingsDefaults.networkIcon
	}

	var body: some View {
		MenuBarTokensView(tokens: tokens, networkIcon: icon)
			.onChange(of: monitor.downloadRate) { _, _ in
				smoothRates()
			}
			.onChange(of: monitor.uploadRate) { _, _ in
				smoothRates()
			}
			.onAppear {
				monitor.setMenuBarNeedsRates(mode == .metrics)
			}
			.onChange(of: mode) { _, newMode in
				monitor.setMenuBarNeedsRates(newMode == .metrics)
			}
			.accessibilityElement(children: .ignore)
			.accessibilityLabel(accessibilitySummary)
	}

	private var tokens: [MenuBarToken] {
		MenuBarLabelBuilder.tokens(
			mode: mode,
			download: shownDown,
			upload: shownUp,
			speed: monitor.negotiatedSpeed,
			unit: unit,
			rateStyle: rateStyle,
			linkSpeedStyle: linkSpeedStyle,
			isConnected: monitor.isConnected == .connected,
			isDegraded: monitor.isLinkDegraded
		)
	}

	private var accessibilitySummary: String {
		switch mode {
		case .icon:
			return monitor.isConnected == .connected ? Strings.connected : Strings.disconnected
		case .metrics:
			let down = MenuBarLabelBuilder.rateText(shownDown, unit: unit, style: rateStyle)
			let up = MenuBarLabelBuilder.rateText(shownUp, unit: unit, style: rateStyle)
			return Strings.menuBarRates(download: down, upload: up)
		case .linkSpeed:
			return Strings.menuBarLinkSpeed(monitor.negotiatedSpeed.displayNegotiatingSpeed)
		}
	}

	// Exponential smoothing with a 2s hold so the label doesn't flicker.
	private func smoothRates() {
		let down = monitor.downloadRate
		let up = monitor.uploadRate
		let now = Date()
		let hasTraffic = (down * 8 >= 1_000) || (up * 8 >= 1_000)
		if hasTraffic {
			lastNonZero = now
		}
		if !hasTraffic, now.timeIntervalSince(lastNonZero) < 2.0 {
			return
		}
		guard now.timeIntervalSince(lastCommit) >= 1.0 else {
			return
		}
		lastCommit = now
		if hasTraffic {
			shownDown = shownDown * 0.6 + down * 0.4
			shownUp = shownUp * 0.6 + up * 0.4
		} else {
			shownDown *= 0.8
			shownUp *= 0.8
			if shownDown * 8 < 1_000 {
				shownDown = 0
			}
			if shownUp * 8 < 1_000 {
				shownUp = 0
			}
		}
	}
}
