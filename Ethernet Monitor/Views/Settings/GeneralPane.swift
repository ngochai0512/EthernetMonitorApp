//
//  GeneralPane.swift
//  Ethernet Monitor
//
//  Login-item and notification preferences.
//
//  Created by Ngọc Hải on 29/8/26.
//

import SwiftUI
import ServiceManagement
import UserNotifications
import os

struct GeneralPane: View {
	@Environment(NetworkMonitor.self) private var monitor
	@State private var launchAtLogin = false
	@State private var languageStore = LanguageStore.shared
	@State private var loginError: String?
	@AppStorage(AppStorageKeys.enableNotifications) private var enableNotifications = AppSettingsDefaults.enableNotifications
	@AppStorage(AppStorageKeys.notifyConnection) private var notifyConnection = AppSettingsDefaults.notifyConnection
	@AppStorage(AppStorageKeys.notifyHalfDuplex) private var notifyHalfDuplex = AppSettingsDefaults.notifyHalfDuplex
	@AppStorage(AppStorageKeys.notifySpeedFallback) private var notifySpeedFallback = AppSettingsDefaults.notifySpeedFallback
	@AppStorage(AppStorageKeys.disableWiFiOnEthernet) private var disableWiFiOnEthernet = AppSettingsDefaults.disableWiFiOnEthernet
	@AppStorage(AppStorageKeys.pingTarget) private var pingTarget = AppSettingsDefaults.pingTarget
	@AppStorage(AppStorageKeys.memoryWarningThresholdMB) private var memoryWarningThreshold = AppSettingsDefaults.memoryWarningThresholdMB
	@State private var notificationError: String?
	private let logger = Logger(subsystem: "EthernetMonitor", category: "General")

	var body: some View {
		Form {
			systemSection
			ethernetSection
			pingSection
			notificationsSection
			performanceSection
		}
		.formStyle(.grouped)
		.onAppear {
			launchAtLogin = SMAppService.mainApp.status == .enabled
		}
		.onChange(of: launchAtLogin) { _, on in
			changeLoginItem(on)
		}
	}

	// MARK: - Sections

	private var systemSection: some View {
		Section(Strings.sectionSystem) {
			Toggle(Strings.startAtLogin, isOn: $launchAtLogin)
				.toggleStyle(.switch)
			Picker(Strings.language, selection: languageSelection) {
				ForEach(AppLanguage.allCases) { language in
					Text(title(for: language)).tag(language)
				}
			}
			if let loginError {
				Text(loginError)
					.font(.caption)
					.foregroundStyle(.red)
			}
		}
	}

	private var ethernetSection: some View {
		Section(Strings.sectionEthernet) {
			Toggle(isOn: $disableWiFiOnEthernet) {
				VStack(alignment: .leading, spacing: 2) {
					Text(Strings.turnOffWiFi)
					Text(Strings.turnOffWiFiDescription)
						.font(.caption)
						.foregroundStyle(.secondary)
				}
			}
			.toggleStyle(.switch)
			if let message = monitor.wifiHandoffMessage {
				Text(message)
					.font(.caption)
					.foregroundStyle(.red)
			}
		}
	}

	private var pingSection: some View {
		Section(Strings.sectionPing) {
			TextField(
				Strings.pingAddress,
				text: $pingTarget,
				prompt: Text(Strings.pingAddressPrompt)
			)
			Text(Strings.pingAddressDescription)
				.font(.caption)
				.foregroundStyle(.secondary)
			if pingAddressIsInvalid {
				Text(Strings.pingAddressInvalid)
					.font(.caption)
					.foregroundStyle(.red)
			}
		}
	}

	/// Empty is valid (gateway); a non-empty value must pass `PingTarget`.
	private var pingAddressIsInvalid: Bool {
		let trimmed = pingTarget.trimmingCharacters(in: .whitespacesAndNewlines)
		return !trimmed.isEmpty && !PingTarget.isValid(trimmed)
	}

	private var notificationsSection: some View {
		Section(Strings.sectionNotifications) {
			Toggle(isOn: $enableNotifications) {
				VStack(alignment: .leading, spacing: 2) {
					Text(Strings.enableNotifications)
					Text(Strings.enableNotificationsDescription)
						.font(.caption)
						.foregroundStyle(.secondary)
				}
			}
			.toggleStyle(.switch)
			.onChange(of: enableNotifications) { _, on in
				if on {
					Task {
						await requestAuthentication()
					}
				}
			}
			if let notificationError {
				Text(notificationError)
					.font(.caption)
					.foregroundStyle(.red)
			}

			if enableNotifications {
				Group {
					Toggle(Strings.notifyConnection, isOn: $notifyConnection)
					Toggle(Strings.notifyHalfDuplex, isOn: $notifyHalfDuplex)
					Toggle(Strings.notifySpeedFallback, isOn: $notifySpeedFallback)
				}
				.padding(.leading, 12)
			}
		}
	}

	private var performanceSection: some View {
		Section(Strings.sectionPerformance) {
			Picker(selection: $memoryWarningThreshold) {
				Text(Strings.memoryWarningOff).tag(0)
				Text(verbatim: "150 MB").tag(150)
				Text(verbatim: "300 MB").tag(300)
			} label: {
				VStack(alignment: .leading, spacing: 2) {
					Text(Strings.memoryWarningThreshold)
					Text(Strings.memoryWarningThresholdDescription)
						.font(.caption)
						.foregroundStyle(.secondary)
				}
			}
		}
	}

	// MARK: - Language

	private var languageSelection: Binding<AppLanguage> {
		Binding(
			get: { languageStore.selection },
			set: { languageStore.select($0) }
		)
	}

	/// Language names render in their own language; only System is translated.
	private func title(for language: AppLanguage) -> String {
		switch language {
		case .system:
			return Strings.languageSystem
		case .english:
			return "English"
		case .vietnamese:
			return "Tiếng Việt"
		}
	}

	// MARK: - Login item

	private func changeLoginItem(_ on: Bool) {
		do {
			if on {
				try SMAppService.mainApp.register()
			} else {
				try SMAppService.mainApp.unregister()
			}
			loginError = nil
		} catch {
			let action = on ? "enable" : "disable"
			logger.error("Failed to \(action, privacy: .public) start at login: \(error.localizedDescription, privacy: .public)")
			loginError = on
				? Strings.loginEnableFailed
				: Strings.loginDisableFailed
			launchAtLogin = SMAppService.mainApp.status == .enabled
		}
	}

	// MARK: - Notifications

	private func requestAuthentication() async {
		do {
			let granted = try await UNUserNotificationCenter.current()
				.requestAuthorization(options: [.alert, .sound])
			if !granted {
				enableNotifications = false
				notificationError = Strings.notificationsDenied
			}
		} catch {
			logger.error("Notification authorization failed: \(error.localizedDescription, privacy: .public)")
			enableNotifications = false
			notificationError = Strings.notificationPermissionFailed
		}
	}
}

#if DEBUG
#Preview {
	GeneralPane()
		.environment(PreviewMonitors.connected())
}
#endif
