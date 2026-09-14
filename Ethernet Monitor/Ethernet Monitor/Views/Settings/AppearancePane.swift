//
//  AppearanceView.swift
//  Ethernet Monitor
//
//  Created by Ngọc Hải on 29/8/26.
//

import SwiftUI

struct AppearancePane: View {
	@AppStorage("rateStyle") private var rateStyleRaw = RateStyle.full.rawValue
	@AppStorage("networkIcon") private var networkIconRaw = NetworkIcon.device.rawValue
	@AppStorage("iconOnly") private var iconOnly = false
	@AppStorage("menuStyle") private var menuStyleRaw = MenuBarStyle.bento.rawValue
	@AppStorage(AppStorageKeys.showRateGraph) private var showRateGraph = true
	@AppStorage(AppStorageKeys.graphInterval) private var graphInterval = 0.5
	
	var body: some View {
		Form {
			Section("Status Symbols") {
				ScrollView(.horizontal, showsIndicators: false) {
					LazyHStack(spacing: 8) {
						ForEach(NetworkIcon.allCases) { icon in
							Button {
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
							.background(
								RoundedRectangle(cornerRadius: 10)
									.fill(networkIconRaw == icon.rawValue ? Color.accentColor.opacity(0.15) : Color.clear)
							)
							.overlay(
								RoundedRectangle(cornerRadius: 10)
									.stroke(networkIconRaw == icon.rawValue ? Color.accentColor : Color.secondary.opacity(0.2),
											lineWidth: networkIconRaw == icon.rawValue ? 2 : 1)
							)
						}
					}
					.padding(.vertical, 2)
				}
				.scrollTargetBehavior(.viewAligned)
				.frame(minHeight: 76)
				.font(.title3)
				.foregroundStyle(.secondary)
				
				Toggle(isOn: $iconOnly) {
					VStack(alignment: .leading, spacing: 2) {
						Text("Icon Only")
						Text("Icons will be showed only. If off, metrics will be displayed together.")
							.font(.caption)
							.foregroundStyle(.secondary)
					}
				}
				.toggleStyle(.switch)
				
				HStack {
					Text("Icon Preview ")
					Spacer()
					let icon = NetworkIcon(rawValue: networkIconRaw) ?? .server
					Group {
						if iconOnly {
							icon.image(for: true)
						} else if icon.isSystemSymbol {
							Label("Connected", systemImage: icon.systemName(for: true))
								.labelStyle(.titleAndIcon)
						} else {
							Label {
								Text("Connected")
							} icon: {
								icon.image(for: true)
							}
							.labelStyle(.titleAndIcon)
						}
					}
					Group {
						if iconOnly {
							icon.image(for: false)
						} else if icon.isSystemSymbol {
							Label("Disconnected", systemImage: icon.systemName(for: false))
						} else {
							Label {
								Text("Disconnected")
							} icon: {
								icon.image(for: false)
							}
						}
					}
				}
			}
			
			Section("Menu Layout") {
				Picker("Style", selection: $menuStyleRaw) {
					ForEach(MenuBarStyle.allCases) { m in Text(m.title).tag(m.rawValue) }
				}
			}
			
			Section("Graph") {
				Toggle("Show live graph", isOn: $showRateGraph)
					.toggleStyle(.switch)
				Picker("Update speed", selection: $graphInterval) {
					Text("Ultra-fast (0.25s)").tag(0.25)
					Text("Fast (0.5s)").tag(0.5)
					Text("Normal (1s)").tag(1.0)
					Text("Power saver (2s)").tag(2.0)
				}
				Text("Faster updates feel smoother but wake CPU more often. Affects menu-bar numbers too.")
					.font(.caption)
					.foregroundStyle(.secondary)
			}
			
			Section("Rate Format") {
				Picker("Format", selection: $rateStyleRaw) {
					ForEach(RateStyle.allCases) { r in Text(r.title).tag(r.rawValue) }
				}
			}
		}
		.formStyle(.grouped)
		.navigationTitle("Appearance")
	}
}

#Preview {
	AppearancePane()
	// FIX: no `.environment(NetworkMonitor())` — matches real app (static).
}
