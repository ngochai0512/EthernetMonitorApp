//
//  MenuHeaderView.swift
//  Ethernet Monitor
//
//  Popover header: title above the log, Settings, About, and Quit actions.
//
//  Created by Ngọc Hải on 14/9/26.
//

import SwiftUI
import AppKit

struct MenuHeaderView: View {
	@Environment(\.openSettings) private var openSettings
	@Environment(\.openWindow) private var openWindow

	var body: some View {
		// The title gets its own line: four action icons beside it would
		// otherwise squeeze the app name in the popover's narrow width.
		VStack(alignment: .leading, spacing: 8) {
			Text(Strings.appName)
				.font(.headline)
			HStack(spacing: 14) {
				Spacer(minLength: 0)
				networkLogButton
				settingsButton
				aboutButton
				quitButton
			}
		}
		// The horizontal inset comes from the menu's own margin, so the title
		// lines up with the cards below it instead of sitting twice as far in.
		.padding(.vertical, 10)
	}

	private var networkLogButton: some View {
		Button {
			openWindow(id: "networkLog")
			NSApp.activate()
			WindowActivation.bringNetworkLogFront()
		} label: {
			Image(systemName: "list.bullet.rectangle")
		}
			.help(Strings.networkLogWindow)
			.accessibilityLabel(Strings.openNetworkLog)
	}

	private var settingsButton: some View {
		Button {
			openSettings()
			NSApp.activate()
			WindowActivation.bringSettingsFront()
		} label: {
			Image(systemName: "gearshape")
		}
			.help(Strings.settings)
			.accessibilityLabel(Strings.openSettings)
	}

	private var aboutButton: some View {
		Button {
			openWindow(id: "about")
		} label: {
			Image(systemName: "info.circle")
		}
			.help(Strings.about)
			.accessibilityLabel(Strings.openAbout)
	}

	private var quitButton: some View {
		Button {
			NSApp.terminate(nil)
		} label: {
			Image(systemName: "power")
		}
			.help(Strings.quit)
			.accessibilityLabel(Strings.quitApp)
	}
}

#Preview {
	MenuHeaderView()
		.frame(width: 200)
}
