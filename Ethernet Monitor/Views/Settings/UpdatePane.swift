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
		let v = Bundle.main.infoDictionary?["CFBundleShortVersionString"] as? String ?? Strings.placeholder
		let b = Bundle.main.infoDictionary?["CFBundleVersion"] as? String ?? Strings.placeholder
		return Strings.aboutVersion(v, build: b)
	}
	
	var body: some View {
		Form {
			Section(Strings.sectionAutomaticUpdates) {
				Toggle(Strings.autoCheckForUpdates, isOn: $autoCheckForUpdate)
					.toggleStyle(.switch)
				Toggle(Strings.autoDownloadUpdates, isOn: $autoDownloadUpdate)
					.toggleStyle(.switch)
					.disabled(!autoCheckForUpdate)
				Toggle(isOn: $autoInstallUpdate) {
					VStack(alignment: .leading, spacing: 2) {
						Text(Strings.autoInstallUpdates)
						Text(Strings.autoInstallDescription)
							.font(.caption)
							.foregroundStyle(.secondary)
					}
				}
					.toggleStyle(.switch)
					.disabled(!autoDownloadUpdate)
				
			}
			
			Section(Strings.sectionVersion) {
				HStack {
					VStack(alignment: .leading, spacing: 2) {
						Text(Strings.currentVersion)
						Text(currentVersion)
							.font(.caption)
							.foregroundStyle(.secondary)
					}
					Spacer()
					Group {
						Image(systemName: "checkmark.seal.fill")
						Text(Strings.upToDate)
					}
					.foregroundStyle(.green)
				}
				
				HStack {
					VStack(alignment: .leading, spacing: 2) {
						Text(Strings.checkForUpdates)
						if let lastChecked {
							Text(Strings.lastChecked(lastChecked))
								.font(.caption)
								.foregroundStyle(.secondary)
						}
					}
					Spacer()
					Button(Strings.checkNow) {
						checkForUpdates()
					}
					.foregroundStyle(.blue)
					.clipShape(RoundedRectangle(cornerRadius: 20))
				}
				
				
			}
			
			Section(Strings.sectionAdvanced) {
				Toggle(isOn: betaSelection) {
					VStack(alignment: .leading, spacing: 2) {
						Text(Strings.betaUpdates)
					}
				}
			}
		}
		.formStyle(.grouped)
		.navigationTitle(Strings.paneUpdates)
		.alert(Strings.betaConfirmTitle, isPresented: $isConfirmingBeta) {
			Button(Strings.cancel, role: .cancel) {}
				.keyboardShortcut(.defaultAction)
			Button(Strings.turnOn, role: .destructive) {
				beta = true
			}
		} message: {
			Text(Strings.betaConfirmMessage)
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
