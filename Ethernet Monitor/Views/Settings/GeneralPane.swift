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
	@AppStorage(AppStorageKeys.enableNotifications) private var enableNotifications = false
	@AppStorage(AppStorageKeys.notifyConnection) private var notifyConnection = true
	@AppStorage(AppStorageKeys.notifyHalfDuplex) private var notifyHalfDuplex = true
	@AppStorage(AppStorageKeys.notifySpeedFallback) private var notifySpeedFallback = true
	@AppStorage(AppStorageKeys.disableWiFiOnEthernet) private var disableWiFiOnEthernet = false
	@State private var notificationError: String?
	private let logger = Logger(subsystem: "EthernetMonitor", category: "General")
	
	var body: some View {
		Form {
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
				.onChange(of: disableWiFiOnEthernet) { _, _ in
					// Apply right away, so switching it on while already docked works
					// without waiting for the next plug event. Call the monitor
					// directly rather than relaying through a notification: that
					// made the effect depend on another window's view being mounted.
					Task {
						await monitor.wifiHandoffSettingChanged()
					}
				}
				if let message = monitor.wifiHandoffMessage {
					Text(message)
						.font(.caption)
						.foregroundStyle(.red)
				}
			}
			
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
						Toggle(Strings.notifySpeedFallback,  isOn: $notifySpeedFallback)
					}
					.padding(.leading, 12)
				}
			}
		}
		.formStyle(.grouped)
		.navigationTitle(Strings.paneGeneral)
		.onAppear {
			if SMAppService.mainApp.status == .enabled {
				launchAtLogin = true
			} else {
				launchAtLogin = false
			}
		}
		.onChange(of: launchAtLogin) { _, on in
			do {
				if on {
					try SMAppService.mainApp.register()
				}
				else {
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
