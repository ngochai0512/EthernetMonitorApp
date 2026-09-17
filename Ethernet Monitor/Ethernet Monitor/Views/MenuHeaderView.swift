//
//  MenuHeaderView.swift
//  Ethernet Monitor
//
//  Created by Ngọc Hải on 14/9/26.
//

import SwiftUI
import AppKit

struct MenuHeaderView: View {
	@Environment(\.openSettings) private var openSettings
    var body: some View {
		HStack {
			Text("Ethernet Monitor")
				.font(.headline)
			Spacer()
			Button {
				// tell other window(s) to give up 'key' status
				NSApp.keyWindow?.resignKey()
				
				// loop through window(s) that comform(s) to these conditions
				for w in NSApp.windows where w.className.contains("NSPopover") || w.className.contains("NSStatusBar") {
					w.orderOut(nil) // forcibly hide other popover window(s)
				}
				
				DispatchQueue.main.async {
					NSApp.activate(ignoringOtherApps: true)
					NSApp.windows.first(where: { $0.isVisible })?.makeKeyAndOrderFront(nil)
				}
				openSettings()
			} label: {
				Image(systemName: "gearshape")
			}
				.help("Settings")
			
			Button {
				NSApp.terminate(nil)
			} label: {
				Image(systemName: "power")
			}
				.help("Quit")
		}
		//.buttonStyle(.borderless)
		.padding(.horizontal, 16)
		.padding(.vertical, 10)
    }
}

#Preview {
    MenuHeaderView()
		.frame(width: 200)
}
