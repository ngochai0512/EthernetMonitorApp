//
//  AppearancePane.swift
//  Ethernet Monitor
//
//  Menu-bar look, layout, and graph preferences.
//
//  Created by Ngọc Hải on 29/8/26.
//

import SwiftUI

struct AppearancePane: View {
	@AppStorage(AppStorageKeys.menuBarMode) private var menuBarModeRaw = AppSettingsDefaults.menuBarMode.rawValue
	@AppStorage(AppStorageKeys.networkIcon) private var networkIconRaw = AppSettingsDefaults.networkIcon.rawValue
	@AppStorage(AppStorageKeys.menuStyle) private var menuStyleRaw = AppSettingsDefaults.menuStyle.rawValue
	@AppStorage(AppStorageKeys.rateStyle) private var rateStyleRaw = AppSettingsDefaults.rateStyle.rawValue
	@AppStorage(AppStorageKeys.linkSpeedStyle) private var linkSpeedStyleRaw = AppSettingsDefaults.linkSpeedStyle.rawValue
	@AppStorage(AppStorageKeys.bandwidthUnit) private var bandwidthUnitRaw = AppSettingsDefaults.bandwidthUnit.rawValue
	@AppStorage(AppStorageKeys.showRateGraph) private var showRateGraph = AppSettingsDefaults.showRateGraph
	@AppStorage(AppStorageKeys.graphInterval) private var graphInterval = AppSettingsDefaults.graphInterval
	@AppStorage(AppStorageKeys.graphSampleCount) private var graphSampleCount = AppSettingsDefaults.graphSampleCount

	private var currentMode: MenuBarMode {
		MenuBarMode(rawValue: menuBarModeRaw) ?? AppSettingsDefaults.menuBarMode
	}

	private var isIconMode: Bool {
		currentMode == .icon
	}

	private var selectedIcon: NetworkIcon {
		NetworkIcon(rawValue: networkIconRaw) ?? AppSettingsDefaults.networkIcon
	}

	private var selectedUnit: BandwidthUnit {
		BandwidthUnit(rawValue: bandwidthUnitRaw) ?? AppSettingsDefaults.bandwidthUnit
	}

	private var selectedRateStyle: RateStyle {
		RateStyle(rawValue: rateStyleRaw) ?? AppSettingsDefaults.rateStyle
	}

	private var selectedLinkSpeedStyle: LinkSpeedStyle {
		LinkSpeedStyle(rawValue: linkSpeedStyleRaw) ?? AppSettingsDefaults.linkSpeedStyle
	}

	// Frozen preview input: 1_550_000 B/s = 12.4 Mbps, 375_000 B/s = 3.0 Mbps.
	private var previewTokens: [MenuBarToken] {
		MenuBarLabelBuilder.tokens(
			mode: currentMode,
			download: 1_550_000,
			upload: 375_000,
			speed: .thousandBaseT,
			unit: selectedUnit,
			rateStyle: selectedRateStyle,
			linkSpeedStyle: selectedLinkSpeedStyle,
			isConnected: true,
			isDegraded: false
		)
	}

	var body: some View {
		Form {
			menuBarSection
			iconSection
			menuLayoutSection
			graphSection
		}
		.formStyle(.grouped)
	}

	// MARK: - Menu bar

	private var menuBarSection: some View {
		Section(Strings.sectionMenuBar) {
			Picker(Strings.mode, selection: $menuBarModeRaw) {
				ForEach(MenuBarMode.allCases) { mode in
					Text(mode.title).tag(mode.rawValue)
				}
			}
			.pickerStyle(.segmented)

			if currentMode == .metrics {
				Picker(Strings.rateFormat, selection: $rateStyleRaw) {
					ForEach(RateStyle.allCases) { style in
						Text(style.title).tag(style.rawValue)
					}
				}
				Picker(Strings.units, selection: $bandwidthUnitRaw) {
					ForEach(BandwidthUnit.allCases) { unit in
						Text(unit.title).tag(unit.rawValue)
					}
				}
			}

			if currentMode == .linkSpeed {
				Picker(Strings.linkSpeedFormat, selection: $linkSpeedStyleRaw) {
					ForEach(LinkSpeedStyle.allCases) { style in
						Text(style.title).tag(style.rawValue)
					}
				}
			}

			HStack {
				Text(Strings.preview)
				Spacer()
				MenuBarTokensView(tokens: previewTokens, networkIcon: selectedIcon)
					.padding(.horizontal, 8)
					.padding(.vertical, 4)
					.background(RoundedRectangle(cornerRadius: 8).fill(.quinary))
			}
		}
	}

	// MARK: - Icon

	private var iconSection: some View {
		Section(Strings.sectionStatusSymbols) {
			ScrollView(.horizontal, showsIndicators: false) {
				LazyHStack(spacing: 8) {
					ForEach(NetworkIcon.allCases) { icon in
						iconButton(icon)
					}
				}
				.padding(.vertical, 2)
			}
			.scrollTargetBehavior(.viewAligned)
			.disabled(!isIconMode)
			.opacity(isIconMode ? 1 : 0.4)
			.frame(minHeight: 76)
			.font(.title3)
			.foregroundStyle(.secondary)

			HStack {
				Text(Strings.iconPreview)
				Spacer()
				selectedIcon.image(for: true)
				selectedIcon.image(for: false)
			}
		}
	}

	private func iconButton(_ icon: NetworkIcon) -> some View {
		let isSelected = networkIconRaw == icon.rawValue
		return Button {
			networkIconRaw = icon.rawValue
		} label: {
			VStack(spacing: 4) {
				icon.image(for: true)
					.resizable()
					.aspectRatio(contentMode: .fit)
					.frame(width: 22, height: 22)
				Text(icon.displayLabel)
					.font(.caption2)
					.lineLimit(1)
			}
			.frame(width: 76, height: 60)
			.contentShape(RoundedRectangle(cornerRadius: 10))
		}
		.buttonStyle(.plain)
		.padding(6)
		.accessibilityLabel(icon.displayLabel)
		.accessibilityAddTraits(isSelected ? .isSelected : [])
		.background(
			RoundedRectangle(cornerRadius: 10)
				.fill(isSelected ? Color.accentColor.opacity(0.15) : Color.clear))
		.overlay(
			RoundedRectangle(cornerRadius: 10)
				.stroke(
					isSelected ? Color.accentColor : Color.secondary.opacity(0.2),
					lineWidth: isSelected ? 2 : 1))
	}

	// MARK: - Layout

	private var menuLayoutSection: some View {
		Section(Strings.sectionMenuLayout) {
			Picker(Strings.style, selection: $menuStyleRaw) {
				ForEach(MenuBarStyle.allCases) { style in
					Text(style.title).tag(style.rawValue)
				}
			}
		}
	}

	// MARK: - Graph

	private var graphSection: some View {
		Section(Strings.sectionGraph) {
			Toggle(Strings.showLiveGraph, isOn: $showRateGraph)
				.toggleStyle(.switch)
			Picker(Strings.updateSpeed, selection: $graphInterval) {
				Text(Strings.updateSpeedUltraFast).tag(0.25)
				Text(Strings.updateSpeedFast).tag(0.5)
				Text(Strings.updateSpeedNormal).tag(1.0)
				Text(Strings.updateSpeedPowerSaver).tag(2.0)
			}
			Picker(Strings.graphSamples, selection: $graphSampleCount) {
				Text(verbatim: "60").tag(60)
				Text(verbatim: "120").tag(120)
				Text(verbatim: "240").tag(240)
				Text(verbatim: "600").tag(600)
			}
			.disabled(!showRateGraph)
			Text(Strings.graphFootnote)
				.font(.caption)
				.foregroundStyle(.secondary)
		}
	}
}

#Preview {
	AppearancePane()
}
