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
	@AppStorage(AppStorageKeys.menuBarMode) private var menuBarModeRaw = MenuBarMode.icon.rawValue
	@AppStorage(AppStorageKeys.menuStyle) private var menuStyleRaw = MenuBarStyle.bento.rawValue
	@AppStorage(AppStorageKeys.networkIcon) private var networkIconRaw = NetworkIcon.server.rawValue
	@AppStorage(AppStorageKeys.rateStyle) private var rateStyleRaw = RateStyle.compact.rawValue
																				
	@State private var shownDown: Double = 0
	@State private var shownUp: Double = 0
	@State private var lastNonZero: Date = .distantPast
	@State private var lastCommit: Date = .distantPast
	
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
				.onAppear { dockIconPolicy.popoverDidOpen() }
				.onDisappear { dockIconPolicy.popoverDidClose() }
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
			let mode = MenuBarMode(rawValue: menuBarModeRaw) ?? .icon
			let connected = networkMonitor.isConnected == .connected
			Group {
				if mode == .icon {
					let icon = NetworkIcon(rawValue: networkIconRaw) ?? .device
					icon.image(for: connected).resizable().aspectRatio(contentMode:.fit).frame(width:16,height:16)
				} else {
					// Placeholder keeps the label width stable when idle.
					Text(metricsText)
						.font(.system(size:12))
						.monospacedDigit()
						.lineLimit(1)
						.fixedSize(horizontal:true,vertical:false)
						.frame(width:90,alignment:.leading)
						.transaction{ $0.animation = nil }
						.onChange(of: networkMonitor.downloadRate){ _,_ in smoothMenuRates(down: networkMonitor.downloadRate, up: networkMonitor.uploadRate) }
						.onChange(of: networkMonitor.uploadRate){ _,_ in smoothMenuRates(down: networkMonitor.downloadRate, up: networkMonitor.uploadRate) }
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
	// Smoothed menu-bar readout; idle shows a stable placeholder.
	private var metricsText: String {
		let idle = (shownDown*8<1_000) && (shownUp*8<1_000)
		if idle {
			return "↓— ↑—"
		}
		let s = RateStyle(rawValue: rateStyleRaw) ?? .compact
		
		return s == .full ? "↓\(shownDown.bandwidthText) ↑\(shownUp.bandwidthText)" : "↓\(shownDown.compactBandwidthText) ↑\(shownUp.compactBandwidthText)"
	}
	// Exponential smoothing with a 2s hold so the label doesn't flicker.
	private func smoothMenuRates(down: Double, up: Double) {
		let now = Date()
		let hasTraffic = (down*8>=1_000) || (up*8>=1_000)
		if hasTraffic {
			lastNonZero = now
		}
		if !hasTraffic, now.timeIntervalSince(lastNonZero) < 2.0 {
			return
		}
		guard now.timeIntervalSince(lastCommit) >= 1.0 else {
			return
		}
		lastCommit = now
		if hasTraffic {
			shownDown = shownDown * 0.6 + down * 0.4
			shownUp = shownUp * 0.6 + up * 0.4
		}
		else {
			shownDown *= 0.8
			shownUp*=0.8
			if shownDown * 8 < 1_000 {
				shownDown = 0
			}
			if shownUp * 8 < 1_000 {
				shownUp = 0
			}
		}
	}
}
private struct AboutCommandButton: View {
	@Environment(\.openWindow) private var openWindow
	var body: some View {
		Button("About Ethernet Monitor") {
			openWindow(id:"about")
			NSApp.activate(ignoringOtherApps:true)
		}
	}
}
