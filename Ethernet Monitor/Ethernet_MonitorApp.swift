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
import Foundation

@main
struct Ethernet_MonitorApp: App {
	@State private var networkMonitor = NetworkMonitor()
	@State private var updater: UpdateCoordinator
	@State private var dockIconPolicy = DockIconPolicy(fronter: SystemAppFronter(), scheduler: MainQueueScheduler())
	@AppStorage(AppStorageKeys.menuStyle) private var menuStyleRaw = AppSettingsDefaults.menuStyle.rawValue

	init() {
		_updater = State(
			initialValue: UpdateCoordinator(
				controller: Self.makeUpdateController()
			)
		)
	}

	var body: some Scene {
		MenuBarExtra {
			let style = MenuBarStyle(rawValue: menuStyleRaw) ?? AppSettingsDefaults.menuStyle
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
		}
		.menuBarExtraStyle(.window)
		Window(Strings.aboutWindow, id: "about") {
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
				.environment(updater)
		}
		.windowResizability(.contentSize)
			.commands {
				CommandGroup(replacing:.appInfo){
					AboutCommandButton()
				}
				CommandGroup(after: .appInfo) {
					Button(Strings.checkForUpdatesMenu) {
						updater.checkForUpdates()
					}
					.disabled(!updater.canCheckForUpdates)

					Divider()
				}
				CommandGroup(replacing:.appTermination){
					Button(Strings.quitApp) {
						NSApp.terminate(nil) }.keyboardShortcut("q")
				}
			}
	}

	private static func makeUpdateController() -> any UpdateControlling {
		#if DEBUG
		let environment = ProcessInfo.processInfo.environment
		let isTesting = ProcessInfo.processInfo.arguments.contains("-uiTesting")
			|| environment["XCTestConfigurationFilePath"] != nil

		if isTesting {
			return PreviewUpdateController()
		}
		#endif

		return SparkleUpdateController()
	}
}
private struct AboutCommandButton: View {
	@Environment(\.openWindow) private var openWindow
	var body: some View {
		Button(Strings.aboutWindow) {
			openWindow(id:"about")
			NSApp.activate()
		}
	}
}
