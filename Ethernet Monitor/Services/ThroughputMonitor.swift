//
//  ThroughputMonitor.swift
//  Ethernet Monitor
//
//  Polls interface byte counters into rates and graph history.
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
			guard let sa = iface.ifa_addr, Int32(sa.pointee.sa_family) == AF_LINK else {
				continue
			}
			// strcmp avoids a String allocation per interface per tick.
			guard let name = iface.ifa_name, strcmp(name, interfaceName) == 0 else {
				continue
			}
			guard let data = iface.ifa_data else {
				break
			}

			let stats = data.assumingMemoryBound(to: if_data.self).pointee
			received = UInt64(stats.ifi_ibytes)
			sent = UInt64(stats.ifi_obytes)
			break
		}
		return InterfaceByteCounts(received: received, sent: sent)
	}
}

// MARK: - ThroughputMonitor

/// Timer-driven byte deltas and rate history. MainActor-only.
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

	/// Mirrored by the NetworkMonitor facade for Observation.
	var downloadRate: Double = 0 // bytes/sec
	var uploadRate: Double = 0 // bytes/sec
	var rateHistory: [RateSample] = []

	/// Fires after each tick so the facade republishes.
	var onUpdate: (() -> Void)?

	init(
		interval: TimeInterval = 0.5,
		byteProvider: InterfaceByteCountProviding? = nil
	) {
		self.config = Configuration(interval: interval)
		// Default resolves here: parameter defaults evaluate nonisolated.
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

	// MARK: - Timer control

	func start(interval: TimeInterval? = nil, resetHistory: Bool = false) {
		let next = interval ?? config.interval
		if timer != nil, next == config.interval, !resetHistory {
			return
		}
		stop(keepRates: true)
		config = Configuration(interval: next)
		if resetHistory {
			rateHistory.removeAll()
			lastByteCounts = nil
		}

		timer = Timer.scheduledTimer(withTimeInterval: next, repeats: true) { [weak self] _ in
			MainActor.assumeIsolated {
				self?.tick(interval: next)
			}
		}
		// Let the kernel coalesce this timer with others to cut wakeups.
		timer?.tolerance = max(0.02, next * 0.1)
	}

	/// True while the sampling timer is scheduled.
	var isRunning: Bool {
		timer != nil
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

	// MARK: - Sampling

	private func tick(interval: TimeInterval) {
		guard interfaceName != "-", !interfaceName.isEmpty else {
			return
		}
		let cur = byteProvider.counts(for: interfaceName)
		if let last = lastByteCounts {
			downloadRate = Double(cur.received >= last.received ? cur.received - last.received : cur.received) / interval
			uploadRate = Double(cur.sent >= last.sent ? cur.sent - last.sent : cur.sent) / interval
		}
		lastByteCounts = cur
		rateHistory.append(RateSample(date: .now, download: downloadRate, upload: uploadRate))
		if rateHistory.count > config.maxSamples {
			rateHistory.removeFirst()
		}
		onUpdate?()
	}

	// Test seam: seeds the previous sample.
	func injectSample(received: UInt64, sent: UInt64) {
		lastByteCounts = InterfaceByteCounts(received: received, sent: sent)
	}
}
