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
	@AppStorage(AppStorageKeys.menuBarMode) private var menuBarModeRaw = MenuBarMode.icon.rawValue
	@AppStorage(AppStorageKeys.networkIcon) private var networkIconRaw = NetworkIcon.server.rawValue
	@AppStorage(AppStorageKeys.menuStyle) private var menuStyleRaw = MenuBarStyle.bento.rawValue
	@AppStorage(AppStorageKeys.rateStyle) private var rateStyleRaw = RateStyle.compact.rawValue
	@AppStorage(AppStorageKeys.linkSpeedStyle) private var linkSpeedStyleRaw = LinkSpeedStyle.compact.rawValue
	@AppStorage(AppStorageKeys.bandwidthUnit) private var bandwidthUnitRaw = BandwidthUnit.bits.rawValue
	@AppStorage(AppStorageKeys.showRateGraph) private var showRateGraph = true
	@AppStorage(AppStorageKeys.graphInterval) private var graphInterval = 0.5

	private var currentMode: MenuBarMode {
		MenuBarMode(rawValue: menuBarModeRaw) ?? .icon
	}

	private var isIconMode: Bool {
		currentMode == .icon
	}

	// Frozen preview input: 1_550_000 B/s = 12.4 Mbps, 375_000 B/s = 3.0 Mbps.
	private var previewTokens: [MenuBarToken] {
		MenuBarLabelBuilder.tokens(
			mode: currentMode,
			download: 1_550_000,
			upload: 375_000,
			speed: .thousandBaseT,
			unit: BandwidthUnit(rawValue: bandwidthUnitRaw) ?? .bits,
			rateStyle: RateStyle(rawValue: rateStyleRaw) ?? .compact,
			linkSpeedStyle: LinkSpeedStyle(rawValue: linkSpeedStyleRaw) ?? .compact,
			isConnected: true,
			isDegraded: false
		)
	}

	var body: some View {
		Form {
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
					MenuBarTokensView(
						tokens: previewTokens,
						networkIcon: NetworkIcon(rawValue: networkIconRaw) ?? .server
					)
					.padding(.horizontal, 8)
					.padding(.vertical, 4)
					.background(RoundedRectangle(cornerRadius: 8).fill(.quinary))
				}
			}
			Section(Strings.sectionStatusSymbols) {
				ScrollView(.horizontal, showsIndicators:false) {
					LazyHStack(spacing:8) {
						ForEach(NetworkIcon.allCases) { icon in
							Button {
								networkIconRaw=icon.rawValue
							} label: {
								VStack(spacing:4) {
									icon.image(for:true)
										.resizable()
										.aspectRatio(contentMode:.fit)
										.frame(width:22,height:22)
								Text(icon.displayLabel)
									.font(.caption2)
									.lineLimit(1)
								}
								.frame(width:76,height:60)
								.contentShape(RoundedRectangle(cornerRadius:10))
						}
							.buttonStyle(.plain)
							.padding(6)
							.accessibilityLabel(icon.displayLabel)
							.accessibilityAddTraits(networkIconRaw == icon.rawValue ? .isSelected : [])
							.background(RoundedRectangle(cornerRadius:10)
								.fill(networkIconRaw==icon.rawValue ? Color.accentColor.opacity(0.15):Color.clear))
							.overlay(RoundedRectangle(cornerRadius:10)
								.stroke(networkIconRaw==icon.rawValue ? Color.accentColor:Color.secondary.opacity(0.2),lineWidth: networkIconRaw==icon.rawValue ? 2:1))
						}
					}
					.padding(.vertical,2)
				}
				.scrollTargetBehavior(.viewAligned)
				.disabled(!isIconMode)
				.opacity(isIconMode ? 1 : 0.4)
				.frame(minHeight:76)
				.font(.title3)
				.foregroundStyle(.secondary)

				HStack{
					Text(Strings.iconPreview)
					Spacer()
					let icon = NetworkIcon(rawValue: networkIconRaw) ?? .server
					icon.image(for:true)
					icon.image(for:false)
				}
			}

			Section(Strings.sectionMenuLayout) {
				Picker(Strings.style, selection: $menuStyleRaw) {
					ForEach(MenuBarStyle.allCases){ m in
						Text(m.title).tag(m.rawValue)
					}
				}
			}

			Section(Strings.sectionGraph) {
				Toggle(Strings.showLiveGraph, isOn: $showRateGraph)
					.toggleStyle(.switch)
				Picker(Strings.updateSpeed, selection: $graphInterval) {
					Text(Strings.updateSpeedUltraFast).tag(0.25)
					Text(Strings.updateSpeedFast).tag(0.5)
					Text(Strings.updateSpeedNormal).tag(1.0)
					Text(Strings.updateSpeedPowerSaver).tag(2.0)
				}
				Text(Strings.graphFootnote)
					.font(.caption)
					.foregroundStyle(.secondary)
			}
		}
		.formStyle(.grouped)
		.navigationTitle(Strings.paneAppearance)
	}
}
#Preview{
	AppearancePane()
}
