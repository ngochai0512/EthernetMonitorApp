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
				WindowActivation.hideMenuPopover()
				DispatchQueue.main.async {
					NSApp.activate(ignoringOtherApps: true)
					WindowActivation.bringSettingsFront()
				}
				openSettings()
			} label: {
				Image(systemName: "gearshape")
			}
				.help("Settings")
				.accessibilityLabel("Open Settings")

			Button {
				WindowActivation.hideMenuPopover()
				openWindow(id: "about")
				DispatchQueue.main.async {
					NSApp.activate(ignoringOtherApps: true)
				}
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
		.padding(.horizontal, 16)
		.padding(.vertical, 10)
    }
}

#Preview {
    MenuHeaderView()
		.frame(width: 200)
}
