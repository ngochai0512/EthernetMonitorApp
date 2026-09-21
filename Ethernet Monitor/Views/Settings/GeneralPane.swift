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

struct GeneralPane: View {
	@State private var launchAtLogin = false
	@State private var loginError: String?
	@AppStorage(AppStorageKeys.enableNotifications) private var enableNotifications = false
	@AppStorage(AppStorageKeys.notifyConnection) private var notifyConnection = true
	@AppStorage(AppStorageKeys.notifyHalfDuplex) private var notifyHalfDuplex = true
	@AppStorage(AppStorageKeys.notifySpeedFallback) private var notifySpeedFallback = true
	@State private var notificationError: String?
	
	var body: some View {
		Form {
			Section("System") {
				Toggle("Start at login", isOn: $launchAtLogin)
					.toggleStyle(.switch)
				if let loginError {
					Text(loginError)
						.font(.caption)
						.foregroundStyle(.red)
				}
			}
			
			Section("Notifications") {
				Toggle(isOn: $enableNotifications) {
					VStack(alignment: .leading, spacing: 2) {
						Text("Enable notifications")
						Text("Alert when losing connection, half-duplex, or link speed fallback. They will not be used for any advertising purposes.")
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
						Toggle("Connect / disconnect", isOn: $notifyConnection)
						Toggle("Half-duplex detected", isOn: $notifyHalfDuplex)
						Toggle("Link speed fallback",  isOn: $notifySpeedFallback)
					}
					.padding(.leading, 12)
				}
			}
		}
		.formStyle(.grouped)
		.navigationTitle("General")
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
				loginError = error.localizedDescription
				launchAtLogin = SMAppService.mainApp.status == .enabled
			}
		}
	}
	
	private func requestAuthentication() async {
		do {
			let granted = try await UNUserNotificationCenter.current()
				.requestAuthorization(options: [.alert, .sound])
			if !granted {
				enableNotifications = false
				notificationError = "Denied in System Settings → Notifications."
			}
		} catch {
			enableNotifications = false
			notificationError = error.localizedDescription
		}
	}
}

#Preview {
	GeneralPane()
}
