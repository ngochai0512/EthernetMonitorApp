//
//  Ethernet_MonitorApp.swift
//  Ethernet Monitor
//
//  Menu-bar entry: popover content, menu label, About window.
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
	@State private var settingsWindow = SettingsWindowController()
	@State private var memoryGuard: MemoryGuard
	@AppStorage(AppStorageKeys.menuStyle) private var menuStyleRaw = AppSettingsDefaults.menuStyle.rawValue

	init() {
		_updater = State(
			initialValue: UpdateCoordinator(
				controller: Self.makeUpdateController()
			)
		)

		let guardInstance = MemoryGuard(settings: AppSettings())
		let alert = MemoryAlertPresenter(memoryGuard: guardInstance)
		guardInstance.onWarning = { warning in
			alert.present(warning)
		}
		_memoryGuard = State(initialValue: guardInstance)
		if !Self.isUITesting {
			guardInstance.start()
		}
	}

	var body: some Scene {
		MenuBarExtra {
			let style = MenuBarStyle(rawValue: menuStyleRaw) ?? AppSettingsDefaults.menuStyle
			Group {
				if style == .bento {
					MenuContentView(onOpenSettings: openSettings)
				} else {
					NetworkInfoView(onOpenSettings: openSettings)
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
		} label: {
			MenuBarLabelView(monitor: networkMonitor)
		}
		.menuBarExtraStyle(.window)
		.commands {
			CommandGroup(replacing: .appInfo) {
				AboutCommandButton()
			}
			CommandGroup(after: .appInfo) {
				Button(Strings.checkForUpdatesMenu) {
					updater.checkForUpdates()
				}
				.disabled(!updater.canCheckForUpdates)

				Divider()
			}
			// Settings lives here because there is no Settings scene to place
			// the standard command; this group always renders.
			CommandGroup(before: .appTermination) {
				Button(Strings.settings) {
					openSettings()
				}
				.keyboardShortcut(",", modifiers: .command)
			}
			CommandGroup(replacing: .appTermination) {
				Button(Strings.quitApp) {
					NSApp.terminate(nil) }.keyboardShortcut("q", modifiers: .command)
			}
		}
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
	}

	/// Settings is an owned window rather than a `Settings` scene, so closing
	/// it can release the panes; see `SettingsWindowController`.
	private func openSettings() {
		settingsWindow.show(networkMonitor: networkMonitor, updater: updater)
	}

	private static func makeUpdateController() -> any UpdateControlling {
		#if DEBUG
		if isUITesting {
			return PreviewUpdateController()
		}
		#endif
		return SparkleUpdateController()
	}

	/// UI tests drive the real UI: no update dialogs, no memory prompt.
	private static var isUITesting: Bool {
		#if DEBUG
		let environment = ProcessInfo.processInfo.environment
		return ProcessInfo.processInfo.arguments.contains("-uiTesting")
			|| environment["XCTestConfigurationFilePath"] != nil
		#else
		return false
		#endif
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
