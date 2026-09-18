//
//  WindowActivation.swift
//  Ethernet Monitor
//

import AppKit

/// Shared window handling for the menu-bar popover and Settings.
/// (Extracted from MenuHeaderView/SettingsView so the matching logic lives once.)
enum WindowActivation {
	/// SwiftUI Settings windows carry this identifier. The visible *title*
	/// follows the selected pane ("General", …), so never match by title.
	static let settingsWindowID = "com_apple_SwiftUI_Settings_window"

	/// Hide menu-bar popover windows before opening another window.
	static func hideMenuPopover() {
		NSApp.keyWindow?.resignKey()
		for window in NSApp.windows
		where window.className.contains("NSPopover") || window.className.contains("NSStatusBar") {
			window.orderOut(nil)
		}
	}

	/// Bring the Settings window front, falling back to the first visible window.
	static func bringSettingsFront() {
		let settings = NSApp.windows.first(where: { $0.identifier?.rawValue == settingsWindowID })
			?? NSApp.windows.first(where: { $0.isVisible })
		settings?.makeKeyAndOrderFront(nil)
	}
}
