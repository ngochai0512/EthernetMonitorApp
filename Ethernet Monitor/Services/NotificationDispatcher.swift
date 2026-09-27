//
//  NotificationDispatcher.swift
//  Ethernet Monitor
//
//  One-line UserNotifications posting behind an injectable protocol.
//
//  Created by Ngọc Hải on 3/9/26.
//

import Foundation
import UserNotifications
import os

protocol NotificationDispatching: Sendable {
	func notify(title: String, body: String)
}

@MainActor
final class NotificationDispatcher: NotificationDispatching {
	static let shared = NotificationDispatcher()

	private let logger = Logger(subsystem: "EthernetMonitor", category: "Notifications")

	func notify(title: String, body: String) {
		let content = UNMutableNotificationContent()
		content.title = title
		content.body = body
		content.sound = .default
		let request = UNNotificationRequest(
			identifier: UUID().uuidString,
			content: content,
			trigger: nil
		)

		UNUserNotificationCenter.current().add(request) { [logger] error in
			if let error {
				logger.error("Failed to post \"\(title, privacy: .public)\": \(error.localizedDescription, privacy: .public)")
			}
		}
	}
}
