//
//  SettingsView.swift
//  Ethernet Monitor
//
//  Settings scene: one tab per pane, each keeping its grouped form.
//
//  Created by Ngọc Hải on 25/8/26.
//

import SwiftUI
import AppKit

enum SettingsPane: String, CaseIterable, Identifiable {
	case general, appearance, usage, updates, about
	var id: String { rawValue }
	var title: String {
		switch self {
		case .general:
			return Strings.paneGeneral
		case .appearance:
			return Strings.paneAppearance
		case .usage:
			return Strings.paneUsage
		case .updates:
			return Strings.paneUpdates
		case .about:
			return Strings.about
		}
	}
	var icon: String {
		switch self {
		case .general:
			return "gearshape"
		case .appearance:
			return "paintbrush"
		case .usage:
			return "chart.bar.xaxis"
		case .updates:
			return "arrow.triangle.2.circlepath"
		case .about:
			return "info.circle"
		}
	}
}

struct SettingsView: View {
	@State private var selected: SettingsPane = .general

	var body: some View {
		TabView(selection: $selected) {
			GeneralPane()
				.tabItem {
					Label(SettingsPane.general.title, systemImage: SettingsPane.general.icon)
				}
				.tag(SettingsPane.general)

			AppearancePane()
				.tabItem {
					Label(SettingsPane.appearance.title, systemImage: SettingsPane.appearance.icon)
				}
				.tag(SettingsPane.appearance)

			UsagePane()
				.tabItem {
					Label(SettingsPane.usage.title, systemImage: SettingsPane.usage.icon)
				}
				.tag(SettingsPane.usage)

			UpdatePane()
				.tabItem {
					Label(SettingsPane.updates.title, systemImage: SettingsPane.updates.icon)
				}
				.tag(SettingsPane.updates)

			AboutView()
				.tabItem {
					Label(SettingsPane.about.title, systemImage: SettingsPane.about.icon)
				}
				.tag(SettingsPane.about)
		}
		.frame(width: 640, height: 480)
		.onAppear {
			// Hold the Dock icon while Settings is open; the policy owns
			// the revert once this window closes.
			NotificationCenter.default.post(name: .auxWindowDidOpen, object: nil)
			// Keep Settings on top; matched by identifier since the title
			// follows the selected pane.
			DispatchQueue.main.async {
				NSApp.activate()
				WindowActivation.bringSettingsFront()
			}
		}
		.onDisappear {
			NotificationCenter.default.post(name: .auxWindowDidClose, object: nil)
		}
	}
}

#if DEBUG
#Preview {
	SettingsView()
		.environment(PreviewMonitors.connected())
		.environment(PreviewUpdates.coordinator)
}
#endif
