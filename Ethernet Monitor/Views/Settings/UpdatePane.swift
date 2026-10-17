//
//  UpdatePane.swift
//  Ethernet Monitor
//
//  Update preferences and manual version check (stub for now).
//
//  Created by Ngọc Hải on 3/9/26.
//

import SwiftUI

struct UpdatePane: View {
	@AppStorage(AppStorageKeys.autoCheckForUpdates) private var autoCheckForUpdate = false
	@AppStorage(AppStorageKeys.autoDownloadUpdates) private var autoDownloadUpdate = false
	@AppStorage(AppStorageKeys.autoInstallUpdates) private var autoInstallUpdate = false
	@AppStorage(AppStorageKeys.beta) private var beta = false
	@State private var isConfirmingBeta = false
	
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
				Toggle(isOn: betaSelection) {
					VStack(alignment: .leading, spacing: 2) {
						Text("Beta updates")
					}
				}
			}
		}
		.formStyle(.grouped)
		.navigationTitle("Updates")
		.alert("Turn on beta updates?", isPresented: $isConfirmingBeta) {
			Button("Cancel", role: .cancel) {}
				.keyboardShortcut(.defaultAction)
			Button("Turn On", role: .destructive) {
				beta = true
			}
		} message: {
			Text("You can experience every latest features before other users. However, it is unstable and may contain bugs. Use with caution.")
		}
	}
	
	private func checkForUpdates() {
		// Stub: records the check time until a real updater lands.
		lastChecked = DateFormatter.localizedString(from: Date(), dateStyle: .medium, timeStyle: .short)
	}
	
	/// Beta updates stay off until the warning is confirmed; the switch never
	/// flips on by itself, so a cancelled prompt leaves it visibly off.
	private var betaSelection: Binding<Bool> {
		Binding(
			get: { beta },
			set: { isOn in
				if isOn {
					isConfirmingBeta = true
				} else {
					beta = false
				}
			}
		)
	}
}

#Preview {
    UpdatePane()
		.frame(width: 500, height: 500)
}
