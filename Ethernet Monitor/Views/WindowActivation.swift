//
//  WindowActivation.swift
//  Ethernet Monitor
//
//  Menu-popover and Settings window handling, shared by both callers.
//

import AppKit

enum WindowActivation {
	/// SwiftUI Settings windows carry this identifier. The visible *title*
	/// follows the selected pane ("General", …), so never match by title.
	static let settingsWindowID = "com_apple_SwiftUI_Settings_window"

	/// Bring the Settings window front. Retries once on the next runloop
	/// because the window may not exist yet on first open.
	static func bringSettingsFront() {
		if let settings = NSApp.windows.first(where: { $0.identifier?.rawValue == settingsWindowID }) {
			settings.makeKeyAndOrderFront(nil)
			return
		}
		DispatchQueue.main.async {
			NSApp.windows.first(where: { $0.identifier?.rawValue == settingsWindowID })?.makeKeyAndOrderFront(nil)
		}
	}
}
