//
//  SettingsView.swift
//  Ethernet Monitor
//
//  Settings window: sidebar navigation across the app's panes.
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
	@State private var selected: SettingsPane? = .general
	
    var body: some View {
		NavigationSplitView {
			List(SettingsPane.allCases, id: \.self, selection: $selected) { p in
				Label(p.title, systemImage: p.icon).tag(p)
			}
			.navigationSplitViewColumnWidth(min: 160, ideal: 180)
			.listStyle(.sidebar)
			.toolbar(removing: .sidebarToggle)
		} detail: {
			Group {
				switch selected {
				case .general: GeneralPane()
				case .appearance: AppearancePane()
				case .usage: UsagePane()
				case .updates: UpdatePane()
				case .about: AboutView()
				case .none: ContentUnavailableView(Strings.selectCategory, systemImage: "sidebar.left")
				}
			}
			.toolbarTitleDisplayMode(.inline)
		}
		.frame(minWidth: 640, idealWidth: 640, minHeight: 480, idealHeight: 480)
		.navigationSplitViewStyle(.balanced)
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
