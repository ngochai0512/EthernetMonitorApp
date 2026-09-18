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

protocol NotificationDispatching: Sendable {
	func notify(title: String, body: String)
}

@MainActor
final class NotificationDispatcher: NotificationDispatching {
	static let shared = NotificationDispatcher()
	
	func notify(title: String, body: String) {
		let content = UNMutableNotificationContent()
		content.title = title
		content.body = body
		content.sound = .default
		
		UNUserNotificationCenter.current().add(
			UNNotificationRequest(identifier: UUID().uuidString, content: content, trigger: nil)
		)
	}
}
