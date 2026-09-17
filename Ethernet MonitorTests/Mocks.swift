//
//  Mocks.swift
//  Ethernet MonitorTests
//

import Foundation
import Network
@testable import Ethernet_Monitor

final class MockPathMonitor: PathMonitoring, @unchecked Sendable {
	var handler: ((NWPath) -> Void)?
	var startQueue: DispatchQueue?
	var cancelCalled = false
	var startCount = 0

	func start(queue: DispatchQueue, handler: @escaping (NWPath) -> Void) {
		self.startQueue = queue
		self.handler = handler
		startCount += 1
	}

	func cancel() {
		cancelCalled = true
	}
}

final class MockNotifier: NotificationDispatching, @unchecked Sendable {
	private let lock = NSLock()
	private(set) var notifications: [(title: String, body: String)] = []

	func notify(title: String, body: String) {
		lock.lock()
		defer { lock.unlock() }
		notifications.append((title: title, body: body))
	}

	var count: Int {
		lock.lock()
		defer { lock.unlock() }
		return notifications.count
	}

	func titles() -> [String] {
		lock.lock()
		defer { lock.unlock() }
		return notifications.map(\.title)
	}
}

final class FixedByteProvider: InterfaceByteCountProviding, @unchecked Sendable {
	let counts: InterfaceByteCounts
	init(received: UInt64 = 0, sent: UInt64 = 0) {
		self.counts = InterfaceByteCounts(received: received, sent: sent)
	}
	func counts(for interface: String) -> InterfaceByteCounts { counts }
}

/// Mutable capture box for `@Sendable` stub closures (avoids
/// "mutation of captured var in concurrently-executing code" warnings).
final class SendableBox<T>: @unchecked Sendable {
	var value: T
	init(_ value: T) { self.value = value }
}

final class IncrementingByteProvider: InterfaceByteCountProviding, @unchecked Sendable {
	var received: UInt64
	var sent: UInt64
	let step: UInt64
	init(received: UInt64 = 0, sent: UInt64 = 0, step: UInt64 = 1000) {
		self.received = received
		self.sent = sent
		self.step = step
	}
	func counts(for interface: String) -> InterfaceByteCounts {
		received += step
		sent += step / 2
		return InterfaceByteCounts(received: received, sent: sent)
	}
}
