//
//  SettingsWindowController.swift
//  Ethernet Monitor
//
//  Owns the Settings window so closing it releases the view tree.
//

import AppKit
import SwiftUI

/// SwiftUI's `Settings` scene keeps its window, and every pane ever shown,
/// alive for the process lifetime. Owning the window lets us release it on
/// close, which is what returns the memory.
@MainActor
final class SettingsWindowController: NSObject, NSWindowDelegate {
	private var window: NSWindow?

	func show(networkMonitor: NetworkMonitor, updater: UpdateCoordinator) {
		if let window {
			NSApp.activate()
			window.makeKeyAndOrderFront(nil)
			return
		}

		let root = SettingsView()
			.environment(networkMonitor)
			.environment(updater)
		let window = NSWindow(contentViewController: NSHostingController(rootView: root))
		window.title = Strings.settings
		// Settings is a fixed-size window, as it was under the Settings scene.
		window.styleMask = [.titled, .closable, .miniaturizable]
		// The controller owns the window; closing must not deallocate it twice.
		window.isReleasedWhenClosed = false
		window.delegate = self
		window.setContentSize(NSSize(width: 640, height: 480))
		window.center()
		self.window = window

		NotificationCenter.default.post(name: .auxWindowDidOpen, object: nil)
		NSApp.activate()
		window.makeKeyAndOrderFront(nil)
	}

	func windowWillClose(_ notification: Notification) {
		NotificationCenter.default.post(name: .auxWindowDidClose, object: nil)
		guard let closing = notification.object as? NSWindow, closing === window else {
			return
		}
		// Dropping the last strong reference releases the window, its hosting
		// controller and the pane view tree; the next open builds a fresh one.
		window = nil
	}
}
