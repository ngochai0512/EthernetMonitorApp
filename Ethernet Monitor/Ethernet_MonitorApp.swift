//
//  Ethernet_MonitorApp.swift
//  Ethernet Monitor
//
//  Menu-bar entry: popover content, menu label, About/Settings scenes.
//
//  Created by Ngọc Hải on 16/8/26.
//
import SwiftUI
import AppKit

@main
struct Ethernet_MonitorApp: App {
	@State private var networkMonitor = NetworkMonitor()
	@State private var dockIconPolicy = DockIconPolicy(fronter: SystemAppFronter(), scheduler: MainQueueScheduler())
	@AppStorage(AppStorageKeys.menuStyle) private var menuStyleRaw = MenuBarStyle.bento.rawValue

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
				.onAppear {
					dockIconPolicy.popoverDidOpen()
					networkMonitor.setPopoverVisible(true)
				}
				.onDisappear {
					dockIconPolicy.popoverDidClose()
					networkMonitor.setPopoverVisible(false)
				}
				.onReceive(NotificationCenter.default.publisher(for: NSMenu.didBeginTrackingNotification)) { note in
					if DockIconPolicy.isAppMenu(note.object as? NSMenu, root: NSApp.mainMenu) {
						dockIconPolicy.appMenuDidOpen()
					}
				}
				.onReceive(NotificationCenter.default.publisher(for: NSMenu.didEndTrackingNotification)) { note in
					if DockIconPolicy.isAppMenu(note.object as? NSMenu, root: NSApp.mainMenu) {
						dockIconPolicy.appMenuDidClose()
					}
				}
				.onReceive(NotificationCenter.default.publisher(for: .auxWindowDidOpen)) { _ in
					dockIconPolicy.auxWindowDidOpen()
				}
				.onReceive(NotificationCenter.default.publisher(for: .auxWindowDidClose)) { _ in
					dockIconPolicy.auxWindowDidClose()
				}
		} label: {
			MenuBarLabelView(monitor: networkMonitor)
				// The label is always mounted, unlike the popover, so this is
				// the one place guaranteed to hear the Settings toggle.
				.onReceive(NotificationCenter.default.publisher(for: .wifiHandoffSettingDidChange)) { _ in
					Task {
						await networkMonitor.wifiHandoffSettingChanged()
					}
				}
		}
		.menuBarExtraStyle(.window)
		Window("About Ethernet Monitor", id: "about") {
			AboutView()
				.onAppear {
					NotificationCenter.default.post(name: .auxWindowDidOpen, object: nil)
				}
				.onDisappear {
					NotificationCenter.default.post(name: .auxWindowDidClose, object: nil)
				}
		}
		.windowResizability(.contentSize)
		.windowStyle(.hiddenTitleBar)
		.defaultPosition(.center)
		
		Settings {
			SettingsView()
				.environment(networkMonitor)
		}
		.windowResizability(.contentSize)
			.commands {
				CommandGroup(replacing:.appInfo){
					AboutCommandButton()
				}
				CommandGroup(replacing:.appTermination){
					Button("Quit Ethernet Monitor"){
						NSApp.terminate(nil) }.keyboardShortcut("q")
				}
			}
	}
}
private struct AboutCommandButton: View {
	@Environment(\.openWindow) private var openWindow
	var body: some View {
		Button("About Ethernet Monitor") {
			openWindow(id:"about")
			NSApp.activate()
		}
	}
}
