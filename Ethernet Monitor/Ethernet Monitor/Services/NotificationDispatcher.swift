//
//  NotificationDispatcher.swift
//  Ethernet Monitor
//
//  Created by Ngọc Hải on 3/9/26.
//

import Foundation
import UserNotifications

@MainActor
final class NotificationDispatcher {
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
