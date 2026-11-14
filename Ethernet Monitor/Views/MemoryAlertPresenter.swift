//
//  MemoryAlertPresenter.swift
//  Ethernet Monitor
//
//  The restart prompt for the memory guard.
//

import AppKit
import Foundation
import SwiftUI

/// AppKit shell around `MemoryGuard`: the guard decides when to warn, this
/// only asks the user and acts on the answer.
@MainActor
final class MemoryAlertPresenter {
	private weak var memoryGuard: MemoryGuard?
	private let defaults: UserDefaults

	init(memoryGuard: MemoryGuard, defaults: UserDefaults = .standard) {
		self.memoryGuard = memoryGuard
		self.defaults = defaults
	}

	/// Shared with the preview below so the copy can't drift from the alert.
	static func message(for warning: MemoryGuard.Warning) -> String {
		Strings.memoryWarningBody(
			usageMB: Int(warning.usageMB.rounded()),
			thresholdMB: warning.thresholdMB
		)
	}

	func present(_ warning: MemoryGuard.Warning) {
		let alert = NSAlert()
		alert.alertStyle = .warning
		alert.messageText = Strings.memoryWarningTitle
		alert.informativeText = Self.message(for: warning)
		// "Later" is the default button so a stray Return can't restart the app.
		alert.addButton(withTitle: Strings.later)
		alert.addButton(withTitle: Strings.restartNow)
		alert.addButton(withTitle: Strings.turnOffMemoryWarnings)

		NSApp.activate()
		switch alert.runModal() {
		case .alertSecondButtonReturn:
			restart()
		case .alertThirdButtonReturn:
			defaults.set(0, forKey: AppStorageKeys.memoryWarningThresholdMB)
		default:
			// "Later", plus Escape: the guard stays quiet until the next launch.
			break
		}
	}

	private func restart() {
		let process = Process()
		process.executableURL = URL(fileURLWithPath: "/usr/bin/open")
		process.arguments = ["-n", Bundle.main.bundlePath]
		// Failure is safe to ignore: quitting still frees the memory, and the
		// user can reopen the app from the menu bar.
		try? process.run()
		NSApp.terminate(nil)
	}
}

#if DEBUG
#Preview("Memory warning") {
	MemoryWarningPreview(warning: MemoryGuard.Warning(usageMB: 168, thresholdMB: 150))
}

/// Stand-in for the AppKit alert, which can't be previewed on its own: same
/// strings and the same button order the presenter builds.
private struct MemoryWarningPreview: View {
	let warning: MemoryGuard.Warning

	var body: some View {
		VStack(alignment: .leading, spacing: 12) {
			HStack(spacing: 8) {
				Image(systemName: "exclamationmark.triangle.fill")
					.foregroundStyle(.yellow)
				Text(Strings.memoryWarningTitle)
					.font(.headline)
			}
			Text(MemoryAlertPresenter.message(for: warning))
				.font(.callout)
				.fixedSize(horizontal: false, vertical: true)
			HStack {
				Spacer()
				Button(Strings.later) {}
					.keyboardShortcut(.defaultAction)
				Button(Strings.restartNow) {}
				Button(Strings.turnOffMemoryWarnings) {}
			}
		}
		.padding(20)
		.frame(width: 420)
	}
}
#endif


