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
			let down = rateText(download, unit: unit, style: rateStyle)
			let up = rateText(upload, unit: unit, style: rateStyle)
			return [.text(metricsText(down: down, up: up))]
		case .linkSpeed:
			return [.text(speed.menuBarText(style: linkSpeedStyle))]
		}
	}

	/// Both rates in one token, so the menu-bar item sizes to the whole
	/// readout and never clips the upload half.
	static func metricsText(down: String, up: String) -> String {
		"↓\(down) ↑\(up)"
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

/// Live menu-bar label; rates come pre-smoothed from the sampler.
struct MenuBarLabelView: View {
	let monitor: NetworkMonitor

	@AppStorage(AppStorageKeys.menuBarMode) private var modeRaw = AppSettingsDefaults.menuBarMode.rawValue
	@AppStorage(AppStorageKeys.networkIcon) private var networkIconRaw = AppSettingsDefaults.networkIcon.rawValue
	@AppStorage(AppStorageKeys.rateStyle) private var rateStyleRaw = AppSettingsDefaults.rateStyle.rawValue
	@AppStorage(AppStorageKeys.linkSpeedStyle) private var linkSpeedStyleRaw = AppSettingsDefaults.linkSpeedStyle.rawValue
	@AppStorage(AppStorageKeys.bandwidthUnit) private var bandwidthUnitRaw = AppSettingsDefaults.bandwidthUnit.rawValue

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
		let label = labelContent
		MenuBarTokensView(tokens: label.tokens, networkIcon: icon)
			.onAppear {
				monitor.setMenuBarNeedsRates(mode == .metrics)
			}
			.onChange(of: mode) { _, newMode in
				monitor.setMenuBarNeedsRates(newMode == .metrics)
			}
			.accessibilityElement(children: .ignore)
			.accessibilityLabel(label.accessibilityLabel)
	}

	/// Rates are read only in metrics mode, so icon and link-speed labels
	/// never subscribe to every sampling tick. One pass feeds both the
	/// tokens and the accessibility label, formatting each rate once.
	private var labelContent: (tokens: [MenuBarToken], accessibilityLabel: String) {
		switch mode {
		case .icon:
			let connected = monitor.isConnected == .connected
			return (
				[.icon(connected: connected, degraded: monitor.isLinkDegraded)],
				connected ? Strings.connected : Strings.disconnected
			)
		case .metrics:
			let down = MenuBarLabelBuilder.rateText(monitor.downloadRate, unit: unit, style: rateStyle)
			let up = MenuBarLabelBuilder.rateText(monitor.uploadRate, unit: unit, style: rateStyle)
			return (
				[.text(MenuBarLabelBuilder.metricsText(down: down, up: up))],
				Strings.menuBarRates(download: down, upload: up)
			)
		case .linkSpeed:
			return (
				[.text(monitor.negotiatedSpeed.menuBarText(style: linkSpeedStyle))],
				Strings.menuBarLinkSpeed(monitor.negotiatedSpeed.displayNegotiatingSpeed)
			)
		}
	}
}

#Preview("Menu bar tokens") {
	VStack(alignment: .leading, spacing: 10) {
		MenuBarTokensView(
			tokens: MenuBarLabelBuilder.tokens(
				mode: .icon,
				download: 0,
				upload: 0,
				speed: .thousandBaseT,
				unit: .bits,
				rateStyle: .compact,
				linkSpeedStyle: .compact,
				isConnected: true,
				isDegraded: false
			),
			networkIcon: .server
		)
		MenuBarTokensView(
			tokens: MenuBarLabelBuilder.tokens(
				mode: .icon,
				download: 0,
				upload: 0,
				speed: .thousandBaseT,
				unit: .bits,
				rateStyle: .compact,
				linkSpeedStyle: .compact,
				isConnected: true,
				isDegraded: true
			),
			networkIcon: .server
		)
		MenuBarTokensView(
			tokens: MenuBarLabelBuilder.tokens(
				mode: .metrics,
				download: 1_550_000,
				upload: 375_000,
				speed: .thousandBaseT,
				unit: .bits,
				rateStyle: .compact,
				linkSpeedStyle: .compact,
				isConnected: true,
				isDegraded: false
			),
			networkIcon: .server
		)
		MenuBarTokensView(
			tokens: MenuBarLabelBuilder.tokens(
				mode: .linkSpeed,
				download: 0,
				upload: 0,
				speed: .thousandBaseT,
				unit: .bits,
				rateStyle: .full,
				linkSpeedStyle: .compact,
				isConnected: true,
				isDegraded: false
			),
			networkIcon: .cable
		)
	}
	.padding()
	.background(Color(nsColor: .windowBackgroundColor))
}

#if DEBUG
#Preview("Live label") {
	MenuBarLabelView(monitor: PreviewMonitors.connected())
		.padding()
		.background(Color(nsColor: .windowBackgroundColor))
}
#endif
