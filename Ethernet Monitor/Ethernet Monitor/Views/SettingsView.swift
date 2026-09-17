//
//  SetiingsView.swift
//  Ethernet Monitor
//
//  Created by Ngọc Hải on 25/8/26.
//

import SwiftUI
import AppKit

enum SettingsPane: String, CaseIterable, Identifiable {
	case general, appearance, updates, about
	var id: String { rawValue }
	var title: String { rawValue.capitalized }
	var icon: String {
		switch self {
		case .general: 
			return "gearshape"
		case .appearance: 
			return "paintbrush"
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
				case .updates: UpdatePane()
				case .about: AboutView()
				case .none: ContentUnavailableView("Select a category", systemImage: "sidebar.left")
				}
			}
			.toolbarTitleDisplayMode(.inline)
		}
		.frame(width: 640, height: 480)
		.navigationSplitViewStyle(.balanced)
		.onAppear {
			// settings window now appears on top of others
			DispatchQueue.main.async {
				NSApp.activate(ignoringOtherApps: true)
				NSApp.windows.first(where: { $0.title == "Settings" })?.makeKeyAndOrderFront(nil)
			}
		}
	}
}

#Preview {
    SettingsView()
}
