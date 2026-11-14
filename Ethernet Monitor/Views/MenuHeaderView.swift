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
	/// Supplied by the app because Settings is no longer a SwiftUI scene.
	var onOpenSettings: () -> Void = {}
	@Environment(\.openWindow) private var openWindow
    var body: some View {
		HStack {
			Text(Strings.appName)
				.font(.headline)
			Spacer()
			Button {
				onOpenSettings()
			} label: {
				Image(systemName: "gearshape")
			}
				.help(Strings.settings)
				.accessibilityLabel(Strings.openSettings)

			Button {
				openWindow(id: "about")
			} label: {
				Image(systemName: "info.circle")
			}
				.help(Strings.about)
				.accessibilityLabel(Strings.openAbout)

			Button {
				NSApp.terminate(nil)
			} label: {
				Image(systemName: "power")
			}
				.help(Strings.quit)
				.accessibilityLabel(Strings.quitApp)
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
