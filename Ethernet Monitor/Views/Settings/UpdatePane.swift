//
//  UpdatePane.swift
//  Ethernet Monitor
//
//  Update preferences and live Sparkle status.
//
//  Created by Ngọc Hải on 3/9/26.
//

import SwiftUI

struct UpdatePane: View {
	@Environment(UpdateCoordinator.self) private var updater
	@AppStorage(AppStorageKeys.beta) private var beta = AppSettingsDefaults.beta
	@State private var isConfirmingBeta = false

	private var currentVersion: String {
		let v = Bundle.main.infoDictionary?["CFBundleShortVersionString"] as? String ?? Strings.placeholder
		let b = Bundle.main.infoDictionary?["CFBundleVersion"] as? String ?? Strings.placeholder
		return Strings.aboutVersion(v, build: b)
	}

	var body: some View {
		Form {
			Section(Strings.sectionAutomaticUpdates) {
				Toggle(Strings.autoCheckForUpdates, isOn: autoCheckBinding)
					.toggleStyle(.switch)

				Toggle(isOn: autoDownloadBinding) {
					VStack(alignment: .leading, spacing: 2) {
						Text(Strings.autoDownloadAndInstallUpdates)
						Text(Strings.autoDownloadDescription)
							.font(.caption)
							.foregroundStyle(.secondary)
					}
				}
				.toggleStyle(.switch)
				.disabled(!updater.automaticallyChecksForUpdates)
			}

			Section(Strings.sectionVersion) {
				HStack(alignment: .firstTextBaseline) {
					VStack(alignment: .leading, spacing: 2) {
						Text(Strings.currentVersion)
						Text(currentVersion)
							.font(.caption)
							.foregroundStyle(.secondary)
					}

					Spacer()
					statusView
				}

				HStack {
					VStack(alignment: .leading, spacing: 2) {
						Text(Strings.checkForUpdates)

						if let date = updater.lastUpdateCheckDate {
							Text(Strings.lastChecked(formatted(date)))
								.font(.caption)
								.foregroundStyle(.secondary)
						}
					}

					Spacer()

					Button(Strings.checkNow) {
						updater.checkForUpdates()
					}
					.disabled(!updater.canCheckForUpdates)
					.foregroundStyle(.blue)
					.clipShape(RoundedRectangle(cornerRadius: 20))
				}
			}

			Section(Strings.sectionAdvanced) {
				Toggle(isOn: betaSelection) {
					Text(Strings.betaUpdates)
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
				updater.betaChannelChanged()
			}
		} message: {
			Text(Strings.betaConfirmMessage)
		}
	}

	@ViewBuilder
	private var statusView: some View {
		switch updater.status {
		case .idle:
			Text(Strings.notCheckedYet)
				.foregroundStyle(.secondary)
		case .checking:
			HStack(spacing: 6) {
				ProgressView()
					.controlSize(.small)
				Text(Strings.checkingForUpdates)
			}
			.foregroundStyle(.secondary)
		case .upToDate:
			Label(Strings.upToDate, systemImage: "checkmark.seal.fill")
				.foregroundStyle(.green)
		case .available(let version):
			Label(Strings.updateAvailable(version), systemImage: "arrow.down.circle.fill")
				.foregroundStyle(.blue)
		case .downloading(let version):
			Label(Strings.downloadingUpdate(version), systemImage: "arrow.down.circle")
				.foregroundStyle(.blue)
		case .installing(let version):
			Label(Strings.installingUpdate(version), systemImage: "arrow.triangle.2.circlepath")
				.foregroundStyle(.blue)
		case .failed:
			Label(Strings.updateCheckFailed, systemImage: "exclamationmark.triangle.fill")
				.foregroundStyle(.red)
		}
	}

	private var autoCheckBinding: Binding<Bool> {
		Binding(
			get: { updater.automaticallyChecksForUpdates },
			set: { updater.setAutomaticallyChecksForUpdates($0) }
		)
	}

	private var autoDownloadBinding: Binding<Bool> {
		Binding(
			get: { updater.automaticallyDownloadsUpdates },
			set: { updater.setAutomaticallyDownloadsUpdates($0) }
		)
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
					updater.betaChannelChanged()
				}
			}
		)
	}

	private func formatted(_ date: Date) -> String {
		date.formatted(date: .abbreviated, time: .shortened)
	}
}

#if DEBUG
#Preview {
	UpdatePane()
		.environment(UpdateCoordinator(controller: PreviewUpdateController()))
		.frame(width: 500, height: 500)
}
#endif
