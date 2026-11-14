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
	func counts(for interface: String) async -> InterfaceByteCounts
}

struct SystemInterfaceByteCountProvider: InterfaceByteCountProviding {
	// sysctl blocks, so the read runs off the main actor.
	nonisolated func counts(for interfaceName: String) async -> InterfaceByteCounts {
		await Task.detached(priority: .utility) {
			Self.readCounts(for: interfaceName)
		}.value
	}

	// Reads if_data64 via NET_RT_IFLIST2: the 32-bit if_data behind getifaddrs
	// wraps about every 3s at 10 GbE and corrupts the rate for that tick.
	nonisolated static func readCounts(for interfaceName: String) -> InterfaceByteCounts {
		let empty = InterfaceByteCounts(received: 0, sent: 0)
		let index = if_nametoindex(interfaceName)
		guard index != 0 else {
			return empty
		}

		var mib: [Int32] = [CTL_NET, PF_ROUTE, 0, 0, NET_RT_IFLIST2, 0]
		var length = 0
		guard sysctl(&mib, UInt32(mib.count), nil, &length, nil, 0) == 0 else {
			return empty
		}
		var buffer = [UInt8](repeating: 0, count: length)
		guard sysctl(&mib, UInt32(mib.count), &buffer, &length, nil, 0) == 0 else {
			return empty
		}

		return buffer.withUnsafeBytes { raw in
			var offset = 0
			while offset + MemoryLayout<if_msghdr>.size <= length {
				let header = raw.loadUnaligned(fromByteOffset: offset, as: if_msghdr.self)
				guard header.ifm_msglen > 0 else {
					break
				}
				if Int32(header.ifm_type) == RTM_IFINFO2 {
					let message = raw.loadUnaligned(fromByteOffset: offset, as: if_msghdr2.self)
					if UInt32(message.ifm_index) == index {
						return InterfaceByteCounts(
							received: message.ifm_data.ifi_ibytes,
							sent: message.ifm_data.ifi_obytes
						)
					}
				}
				offset += Int(header.ifm_msglen)
			}
			return empty
		}
	}
}

// MARK: - Sampling

/// Sampling surface the facade depends on; tests and previews inject frozen doubles.
@MainActor
protocol ThroughputSampling: AnyObject {
	var downloadRate: Double { get }
	var uploadRate: Double { get }
	var rateHistory: [RateSample] { get }
	var isRunning: Bool { get }
	var onUpdate: (() -> Void)? { get set }

	func setInterface(_ name: String)
	func resetRates()
	func start(interval: TimeInterval?, resetHistory: Bool)
	func stop(keepRates: Bool)
}

// MARK: - ThroughputMonitor

/// Timer-driven byte deltas and rate history. MainActor-only.
@MainActor
final class ThroughputMonitor: ThroughputSampling {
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
	private var sampleInFlight = false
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
		guard interfaceName != "-", !interfaceName.isEmpty, !sampleInFlight else {
			return
		}
		sampleInFlight = true
		let name = interfaceName
		Task { [weak self] in
			guard let self else {
				return
			}
			let cur = await self.byteProvider.counts(for: name)
			self.sampleInFlight = false
			self.record(cur, interface: name, interval: interval)
		}
	}

	private func record(_ cur: InterfaceByteCounts, interface: String, interval: TimeInterval) {
		guard timer != nil, interface == interfaceName else {
			return
		}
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
}
