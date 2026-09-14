//
//  Ethernet_MonitorApp.swift
//  Ethernet Monitor
//
//  Created by Ngọc Hải on 16/8/26.
//

import SwiftUI
import AppKit

@main
struct Ethernet_MonitorApp: App {
	@State private var networkMonitor = NetworkMonitor()
	@AppStorage("menuStyle") private var menuStyleRaw = MenuBarStyle.bento.rawValue
	@AppStorage("networkIcon") private var networkIconRaw = NetworkIcon.server.rawValue
	@AppStorage("iconOnly") private var iconOnly = false
	
    var body: some Scene {
        MenuBarExtra {
			let style = MenuBarStyle(rawValue: menuStyleRaw) ?? .bento
			Group {
				if style == .bento {
					MenuContentView()
				} else {
					NetworkInfoView()
				}
			}
			.environment(networkMonitor)
			
		} label: {
			let icon = NetworkIcon(rawValue: networkIconRaw) ?? .server
			let connected = networkMonitor.isConnected == .connected
			
			if connected, !iconOnly {
				Label {
					Text("↓\(networkMonitor.downloadRate.compactBandwidthText) ↑\(networkMonitor.uploadRate.compactBandwidthText)")
				} icon: {
					icon.image(for: connected)
						.resizable()
						.aspectRatio(contentMode: .fit)
						.frame(width: 18, height: 18)
				}
			} else {
				icon.image(for: connected)
					.resizable()
					.aspectRatio(contentMode: .fit)
					.frame(width: 18, height: 18)
			}
		}
		.menuBarExtraStyle(.window)
		
		Window("About Ethernet Monitor", id: "about") {
			AboutView()
		}
		.windowResizability(.contentSize)
		.windowStyle(.hiddenTitleBar)
		.defaultPosition(.center)
		
		Settings {
			SettingsView()
		}
		.windowResizability(.contentSize)
		
		.commands {
			CommandGroup(replacing: .appInfo) {
				// use a helper view to get openWindow — commands closure can capture via SwiftUI env
				AboutCommandButton()
			}
			// optional: add Quit visible in MenuBarExtra app
			CommandGroup(replacing: .appTermination) {
				Button("Quit Ethernet Monitor") { NSApp.terminate(nil) }
					.keyboardShortcut("q")
			}
		}
    }
}

private struct AboutCommandButton: View {
	@Environment(\.openWindow) private var openWindow
	var body: some View {
		Button("About Ethernet Monitor") {
			openWindow(id: "about")
			NSApp.activate(ignoringOtherApps: true) // ensure About comes to front when LSDisplayed as accessory
		}
	}
}
