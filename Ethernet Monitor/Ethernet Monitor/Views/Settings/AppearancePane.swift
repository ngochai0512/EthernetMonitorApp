//
//  AppearanceView.swift
//  Ethernet Monitor
//
//  Created by Ngọc Hải on 29/8/26.
//

import SwiftUI
struct AppearancePane: View {
	@AppStorage(AppStorageKeys.menuBarMode) private var menuBarModeRaw = MenuBarMode.icon.rawValue // NEW
	@AppStorage(AppStorageKeys.networkIcon) private var networkIconRaw = NetworkIcon.device.rawValue
	@AppStorage(AppStorageKeys.menuStyle) private var menuStyleRaw = MenuBarStyle.bento.rawValue
	@AppStorage(AppStorageKeys.rateStyle) private var rateStyleRaw = RateStyle.compact.rawValue // RESTORED (only shown in metrics mode)
	@AppStorage(AppStorageKeys.showRateGraph) private var showRateGraph = true
	@AppStorage(AppStorageKeys.graphInterval) private var graphInterval = 0.5
	var body: some View {
		Form {
			Section("Menu Bar") { // NEW section
				Picker("Mode", selection: $menuBarModeRaw){ ForEach(MenuBarMode.allCases){m in Text(m.title).tag(m.rawValue)} }.pickerStyle(.segmented)
				if MenuBarMode(rawValue: menuBarModeRaw) == .metrics {
					Picker("Format", selection: $rateStyleRaw){ ForEach(RateStyle.allCases){r in Text(r.title).tag(r.rawValue)} }
				}
			}
			Section("Status Symbols") {
				ScrollView(.horizontal, showsIndicators:false){
					LazyHStack(spacing:8){ ForEach(NetworkIcon.allCases){ icon in
						Button{ networkIconRaw=icon.rawValue } label:{
							VStack(spacing:4){ icon.image(for:true).resizable().aspectRatio(contentMode:.fit).frame(width:22,height:22)
								Text(icon.displayLabel).font(.caption2).lineLimit(1) }.frame(width:76,height:60).contentShape(RoundedRectangle(cornerRadius:10))
						}.buttonStyle(.plain).padding(6)
							.accessibilityLabel(icon.displayLabel)
							.accessibilityAddTraits(networkIconRaw == icon.rawValue ? .isSelected : [])
							.background(RoundedRectangle(cornerRadius:10).fill(networkIconRaw==icon.rawValue ? Color.accentColor.opacity(0.15):Color.clear))
							.overlay(RoundedRectangle(cornerRadius:10).stroke(networkIconRaw==icon.rawValue ? Color.accentColor:Color.secondary.opacity(0.2),lineWidth: networkIconRaw==icon.rawValue ? 2:1))
					} }.padding(.vertical,2)
				}.scrollTargetBehavior(.viewAligned).frame(minHeight:76).font(.title3).foregroundStyle(.secondary)
				HStack{ Text("Icon Preview "); Spacer(); let icon = NetworkIcon(rawValue: networkIconRaw) ?? .server; icon.image(for:true); icon.image(for:false) }
				// NEW: metrics preview when needed
				if MenuBarMode(rawValue: menuBarModeRaw) == .metrics {
					HStack{ Text("Metrics Preview "); Spacer(); Text("↓12M ↑3M").font(.system(size:12)).monospacedDigit().foregroundStyle(.secondary) }
				}
			}
			Section("Menu Layout"){ Picker("Style", selection: $menuStyleRaw){ ForEach(MenuBarStyle.allCases){m in Text(m.title).tag(m.rawValue)} } }
			Section("Graph"){
				Toggle("Show live graph", isOn: $showRateGraph).toggleStyle(.switch)
				Picker("Update speed", selection: $graphInterval){ Text("Ultra-fast (0.25s)").tag(0.25); Text("Fast (0.5s)").tag(0.5); Text("Normal (1s)").tag(1.0); Text("Power saver (2s)").tag(2.0) }
				Text("Faster updates feel smoother but wake CPU more often. Affects live graph and menu bar metrics.").font(.caption).foregroundStyle(.secondary) // RESTORED suffix
			}
		}.formStyle(.grouped).navigationTitle("Appearance")
	}
}
#Preview{ AppearancePane() }
