//
//  MenuHeaderView.swift
//  Ethernet Monitor
//
//  Popover header: title plus Settings and Quit actions.
//
//  Created by Ngọc Hải on 14/9/26.
//

import SwiftUI
import AppKit

struct MenuHeaderView: View {
	@Environment(\.openSettings) private var openSettings
	@Environment(\.openWindow) private var openWindow
    var body: some View {
		HStack {
			Text("Ethernet Monitor")
				.font(.headline)
			Spacer()
			Button {
				openSettings()
			} label: {
				Image(systemName: "gearshape")
			}
				.help("Settings")
				.accessibilityLabel("Open Settings")

			Button {
				openWindow(id: "about")
			} label: {
				Image(systemName: "info.circle")
			}
				.help("About")
				.accessibilityLabel("Open About")

			Button {
				NSApp.terminate(nil)
			} label: {
				Image(systemName: "power")
			}
				.help("Quit")
				.accessibilityLabel("Quit Ethernet Monitor")
		}
		// The horizontal inset comes from the menu's own margin, so the title
		// lines up with the cards below it instead of sitting twice as far in.
		.padding(.vertical, 10)
    }
}

#Preview {
    MenuHeaderView()
		.frame(width: 200)
}
