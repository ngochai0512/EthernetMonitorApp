//
//  UpdatePane.swift
//  Ethernet Monitor
//
//  Created by Ngọc Hải on 3/9/26.
//

import SwiftUI

struct UpdatePane: View {
	@AppStorage(AppStorageKeys.autoCheckForUpdates) private var autoCheckForUpdate = false
	@AppStorage(AppStorageKeys.autoDownloadUpdates) private var autoDownloadUpdate = false
	@AppStorage(AppStorageKeys.autoInstallUpdates) private var autoInstallUpdate = false
	@AppStorage(AppStorageKeys.beta) private var beta = false
	
	@State private var lastChecked: String?
	private var currentVersion: String {
		let v = Bundle.main.infoDictionary?["CFBundleShortVersionString"] as? String ?? "—"
		let b = Bundle.main.infoDictionary?["CFBundleVersion"] as? String ?? "—"
		return "\(v) (\(b))"
	}
	
	var body: some View {
		Form {
			Section("Automatic Updates") {
				Toggle("Automatically check for updates in the background", isOn: $autoCheckForUpdate)
					.toggleStyle(.switch)
				Toggle("Automatically download updates", isOn: $autoDownloadUpdate)
					.toggleStyle(.switch)
					.disabled(!autoCheckForUpdate)
				Toggle(isOn: $autoInstallUpdate) {
					VStack(alignment: .leading, spacing: 2) {
						Text("Automatically install updates")
						Text("Download requires check; install requires download.")
							.font(.caption)
							.foregroundStyle(.secondary)
					}
				}
					.toggleStyle(.switch)
					.disabled(!autoDownloadUpdate)
				
			}
			
			Section("Version") {
				HStack {
					VStack(alignment: .leading, spacing: 2) {
						Text("Current version")
						Text(currentVersion)
							.font(.caption)
							.foregroundStyle(.secondary)
					}
					Spacer()
					Group {
						Image(systemName: "checkmark.seal.fill")
						Text("Up-to-date")
					}
					.foregroundStyle(.green)
				}
				
				HStack {
					VStack(alignment: .leading, spacing: 2) {
						Text("Check for updates")
						if let lastChecked {
							Text("Last checked: \(lastChecked)")
								.font(.caption)
								.foregroundStyle(.secondary)
						}
					}
					Spacer()
					Button("Check now") {
						checkForUpdates()
					}
					.foregroundStyle(.blue)
					.clipShape(RoundedRectangle(cornerRadius: 20))
				}
				
				
			}
			
			Section("Advanced") {
				Toggle(isOn: $beta) {
					VStack(alignment: .leading, spacing: 2) {
						Text("Beta updates")
						Text("You can experience every latest features before other users. However, it is unstable and may contain bugs. Use with caution.")
							.font(.caption)
							.foregroundStyle(.secondary)
					}
				}
			}
		}
		.formStyle(.grouped)
		.navigationTitle("Updates")
	}
	
	private func checkForUpdates() {
		lastChecked = DateFormatter.localizedString(from: Date(), dateStyle: .medium, timeStyle: .short)
		// Sparkle (when added):
		//   updaterController.updater.checkForUpdates()
		// Without Sparkle (stub for now):
	//	NSWorkspace.shared.open(URL(string: "https://github.com/anomalyco/opencode/releases")!)
	}
}

#Preview {
    UpdatePane()
		.frame(width: 500, height: 500)
}
