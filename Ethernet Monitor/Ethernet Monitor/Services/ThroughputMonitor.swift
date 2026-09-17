//
//  ThroughputMonitor.swift
//  Ethernet Monitor
//
//  Created by Refactor on 17/9/26.
//

import Foundation

// MARK: - Byte counts

struct InterfaceByteCounts: Sendable {
	let received: UInt64
	let sent: UInt64
}

protocol InterfaceByteCountProviding: Sendable {
	func counts(for interface: String) -> InterfaceByteCounts
}

struct SystemInterfaceByteCountProvider: InterfaceByteCountProviding {
	func counts(for interfaceName: String) -> InterfaceByteCounts {
		var received: UInt64 = 0
		var sent: UInt64 = 0

		var ifaddrPtr: UnsafeMutablePointer<ifaddrs>?
		guard getifaddrs(&ifaddrPtr) == 0, let firstAddr = ifaddrPtr else {
			return InterfaceByteCounts(received: 0, sent: 0)
		}
		defer { freeifaddrs(ifaddrPtr) }

		var ptr: UnsafeMutablePointer<ifaddrs>? = firstAddr
		while let current = ptr {
			defer { ptr = current.pointee.ifa_next }
			let iface = current.pointee
			guard let sa = iface.ifa_addr, Int32(sa.pointee.sa_family) == AF_LINK else { continue }
			guard String(cString: iface.ifa_name) == interfaceName else { continue }
			guard let data = iface.ifa_data else { continue }

			let stats = data.assumingMemoryBound(to: if_data.self).pointee
			received = UInt64(stats.ifi_ibytes)
			sent = UInt64(stats.ifi_obytes)
		}
		return InterfaceByteCounts(received: received, sent: sent)
	}
}

// MARK: - ThroughputMonitor

/// Owns the polling timer, byte deltas, and rate history.
/// Must be used on MainActor (mirrors NetworkMonitor's isolation).
@MainActor
final class ThroughputMonitor {
	struct Configuration {
		var interval: TimeInterval
		var maxSamples: Int {
			max(20, Int(60.0 / interval) + 10)
		}
	}

	private let byteProvider: InterfaceByteCountProviding
	private var timer: Timer?
	private var config: Configuration
	private var lastByteCounts: InterfaceByteCounts?
	private var interfaceName: String = "-"

	/// Observed by NetworkMonitor facade; published there.
	var downloadRate: Double = 0 // bytes/sec
	var uploadRate: Double = 0
	var rateHistory: [RateSample] = []

	/// Callback to notify facade of new rates (so facade can trigger Observation).
	var onUpdate: (() -> Void)?

	init(
		interval: TimeInterval = 0.5,
		byteProvider: InterfaceByteCountProviding? = nil
	) {
		self.config = Configuration(interval: interval)
		// NOTE: default resolves here, not as a parameter default, because
		// default-argument values evaluate nonisolated. `nil` = system default.
		self.byteProvider = byteProvider ?? SystemInterfaceByteCountProvider()
	}

	deinit {
		timer?.invalidate()
	}

	func setInterface(_ name: String) {
		guard name != interfaceName else { return }
		interfaceName = name
		lastByteCounts = nil
		downloadRate = 0
		uploadRate = 0
	}

	func resetRates() {
		lastByteCounts = nil
		downloadRate = 0
		uploadRate = 0
	}

	// MARK: Timer control

	func start(interval: TimeInterval? = nil, resetHistory: Bool = false) {
		let next = interval ?? config.interval
		if timer != nil, next == config.interval, !resetHistory { return }
		stop(keepRates: true)
		config = Configuration(interval: next)
		if resetHistory { rateHistory.removeAll(); lastByteCounts = nil }

		timer = Timer.scheduledTimer(withTimeInterval: next, repeats: true) { [weak self] _ in
			MainActor.assumeIsolated {
				self?.tick(interval: next)
			}
		}
	}

	func setInterval(_ interval: TimeInterval) {
		start(interval: interval)
	}

	func stop(keepRates: Bool = false) {
		timer?.invalidate()
		timer = nil
		if !keepRates {
			lastByteCounts = nil
			downloadRate = 0
			uploadRate = 0
		}
	}

	// MARK: Sampling

	private func tick(interval: TimeInterval) {
		guard interfaceName != "-", !interfaceName.isEmpty else { return }
		let cur = byteProvider.counts(for: interfaceName)
		if let last = lastByteCounts {
			downloadRate = Double(cur.received >= last.received ? cur.received - last.received : cur.received) / interval
			uploadRate = Double(cur.sent >= last.sent ? cur.sent - last.sent : cur.sent) / interval
		}
		lastByteCounts = cur
		rateHistory.append(RateSample(date: .now, download: downloadRate, upload: uploadRate))
		if rateHistory.count > config.maxSamples { rateHistory.removeFirst() }
		onUpdate?()
	}

	// Exposed for tests
	func injectSample(received: UInt64, sent: UInt64) {
		lastByteCounts = InterfaceByteCounts(received: received, sent: sent)
	}
}
