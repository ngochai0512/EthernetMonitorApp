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
	/// The scene keeps its view alive after close; drop the panes and their
	/// charts while the window is not showing, then rebuild on reopen.
	@State private var isMounted = true

	var body: some View {
		Group {
			if isMounted {
				tabs
			} else {
				Color.clear
					.frame(width: 640, height: 480)
			}
		}
		.onAppear {
			isMounted = true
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
			isMounted = false
			NotificationCenter.default.post(name: .auxWindowDidClose, object: nil)
		}
		.onReceive(NotificationCenter.default.publisher(for: NSWindow.willCloseNotification)) { note in
			guard isSettingsWindow(note.object) else {
				return
			}
			isMounted = false
		}
		.onReceive(NotificationCenter.default.publisher(for: NSWindow.didBecomeKeyNotification)) { note in
			guard isSettingsWindow(note.object) else {
				return
			}
			isMounted = true
		}
	}

	private var tabs: some View {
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

			// The chart is only built while its tab is showing; switching
			// away releases its rendering caches.
			UsagePane(isActive: selected == .usage)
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
	}

	private func isSettingsWindow(_ object: Any?) -> Bool {
		(object as? NSWindow)?.identifier?.rawValue == WindowActivation.settingsWindowID
	}
}

#if DEBUG
#Preview {
	SettingsView()
		.environment(PreviewMonitors.connected())
		.environment(PreviewUpdates.coordinator)
}
#endif
