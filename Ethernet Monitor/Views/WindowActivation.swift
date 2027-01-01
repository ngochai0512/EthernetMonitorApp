//
//  WindowActivation.swift
//  Ethernet Monitor
//
//  Brings scene-created windows in front of other apps.
//

import AppKit

enum WindowActivation {
	/// SwiftUI Settings windows carry this identifier. The visible *title*
	/// follows the selected pane ("General", …), so never match by title.
	static let settingsWindowID = "com_apple_SwiftUI_Settings_window"

	/// Bring the Settings window front. Retries briefly because the scene
	/// may not have created its window yet on first open.
	static func bringSettingsFront() {
		bringSettingsFront(attemptsRemaining: 10)
	}

	private static func bringSettingsFront(attemptsRemaining: Int) {
		if let window = NSApp.windows.first(where: { $0.identifier?.rawValue == settingsWindowID }) {
			bringFront(window)
			return
		}
		guard attemptsRemaining > 0 else {
			return
		}
		DispatchQueue.main.asyncAfter(deadline: .now() + 0.05) {
			MainActor.assumeIsolated {
				bringSettingsFront(attemptsRemaining: attemptsRemaining - 1)
			}
		}
	}

	/// Bring the network log window front. Its title is fixed, unlike
	/// Settings, so it identifies the window lazily created by `openWindow`.
	static func bringNetworkLogFront() {
		if let window = NSApp.windows.first(where: { $0.title == Strings.networkLogWindow }) {
			bringFront(window)
			return
		}
		// The just-opened scene may not have created its window yet.
		DispatchQueue.main.async {
			MainActor.assumeIsolated {
				if let window = NSApp.windows.first(where: { $0.title == Strings.networkLogWindow }) {
					bringFront(window)
				}
			}
		}
	}

	/// Bring a window front even when the app was not active.
	static func bringFront(_ window: NSWindow) {
		NSApp.activate()
		if window.isMiniaturized {
			window.deminiaturize(nil)
		}
		window.makeKeyAndOrderFront(nil)
		// Cooperative activation can leave the window behind the previously
		// active app; ordering regardless puts it on top in the same pass.
		window.orderFrontRegardless()
	}
}
