//
//  NetworkMonitor.swift
//  Ethernet Monitor
//
//  Created by Ngọc Hải on 17/8/26.
//

import Foundation
import Observation
import Network

@Observable
@MainActor
final class NetworkMonitor {
	private let pathMonitor = NWPathMonitor()
	private let queue = DispatchQueue(label: "NetworkMonitor")
	
	var isConnected: Status = .disconnected
	var connectionType: ConnectionType = .other
	var interfaceName = "-"
	var ipv4Address: String = "-"
	var ipv6Address: String = "-"
	var gateway: String = "-"
	var negotiatedSpeed: NegotiatingSpeed = .unknown
	var duplexMode: DuplexMode = .unknown
	
	// live speed
	var downloadRate: Double = 0   // bytes/sec
	var uploadRate: Double = 0     // bytes/sec
	
	var rateHistory: [RateSample] = []
	@ObservationIgnored private var isRecordingRates = false
	@ObservationIgnored private var graphInterval = 0.5
	
	
	func startRateRecording() {
		isRecordingRates = true
		
		if rateHistory.isEmpty {
			rateHistory.append(RateSample(date: .now, download: downloadRate, upload: uploadRate))
		}
	}
	func stopRateRecording() {
		isRecordingRates = false
		// keep last frame so closing/reopening doesn't flash empty; clear on next start
	}
	
	@ObservationIgnored private var previousStatus: Status = .disconnected
	@ObservationIgnored private var previousDuplex: DuplexMode = .unknown
	@ObservationIgnored private var previousSpeed: NegotiatingSpeed = .unknown
	@ObservationIgnored private var lastMediaRefresh: Date = .distantPast
	
	@ObservationIgnored private var shouldNotifyConnection: Bool {
		UserDefaults.standard.bool(forKey: "enableNotifications") &&
		UserDefaults.standard.bool(forKey: "notifyConnection")
	}
	@ObservationIgnored private var shouldNotifyHalfDuplex: Bool {
		UserDefaults.standard.bool(forKey: "enableNotifications") &&
		UserDefaults.standard.bool(forKey: "notifyHalfDuplex")
	}
	@ObservationIgnored private var shouldNotifySpeedFallback: Bool {
		UserDefaults.standard.bool(forKey: "enableNotifications") &&
		UserDefaults.standard.bool(forKey: "notifySpeedFallback")
	}
	
	@ObservationIgnored fileprivate var byteCounterTimer: Timer?
	@ObservationIgnored fileprivate var lastByteCounts: InterfaceByteCounts?
	
	init() {
		pathMonitor.pathUpdateHandler = { [weak self] path in
			guard let self else { return }
			Task { @MainActor in
				self.update(from: path)
			}
		}
		pathMonitor.start(queue: queue)
		startByteCounter()
		let saved = UserDefaults.standard.double(forKey: AppStorageKeys.graphInterval)
		startByteCounter(interval: saved > 0 ? saved : 0.5, resetHistory: true)
		isRecordingRates = true
	}
	
	deinit {
		byteCounterTimer?.invalidate()
		pathMonitor.cancel()
	}
	
	private func update(from path: NWPath) {
		let oldInterface = interfaceName
		let oldStatus = isConnected
		let newStatus: Status = path.status == .satisfied ? .connected : .disconnected
		
		let newConnectionType: ConnectionType
		if path.usesInterfaceType(.wiredEthernet) {
			newConnectionType = .ethernet
		} else if path.usesInterfaceType(.wifi) {
			newConnectionType = .wifi
		} else if path.usesInterfaceType(.cellular) {
			newConnectionType = .cellular
		} else {
			newConnectionType = (path.status == .satisfied) ? .other : .disconnected
		}
		
		let interfacePriority: (NWInterface.InterfaceType) -> Int = { type in
			switch type {
			case .wiredEthernet:
				return 0
			case .wifi:
				return 1
			case .cellular:
				return 2
			default:
				return 3
			}
		}
		let newInterfaceName = path.availableInterfaces
			.filter { path.usesInterfaceType($0.type) }
			.sorted { interfacePriority($0.type) < interfacePriority($1.type) }
			.first?.name ?? "-"
		
		if newStatus != previousStatus {
			if newStatus == .connected {
				if shouldNotifyConnection {
					NotificationDispatcher.shared.notify(
						title: "Connected",
						body: "Now connected via \(newConnectionType.displayName) (\(newInterfaceName)).")
				}
			} else {
				if shouldNotifyConnection {
					NotificationDispatcher.shared.notify(
						title: "Disconnected",
						body: "\(oldInterface) went offline.")
				}
			}
			previousStatus = newStatus
		}
		
		if newStatus == .disconnected {
			downloadRate = 0
			uploadRate = 0
			lastByteCounts = nil
		}
		
		if oldInterface != newInterfaceName {
			lastByteCounts = nil
			downloadRate = 0
			uploadRate = 0
		}
		
		isConnected = newStatus
		connectionType = newConnectionType
		interfaceName = newInterfaceName
		
		if oldInterface != newInterfaceName || oldStatus != newStatus {
			refreshAddresses()
			Task {
				await refreshMediaInfo()
				await refreshGateway()
			}
		}
	}
	
	nonisolated private static func ipAddress(for iface: String) -> (ipv4: String?, ipv6: String?) {
		var ifaddrPtr: UnsafeMutablePointer<ifaddrs>?
		guard getifaddrs(&ifaddrPtr) == 0, let firstAddr = ifaddrPtr else {
			return (nil, nil)
		}
		defer { freeifaddrs(ifaddrPtr) }
		
		var ipv4: String?, ipv6: String?
		var ptr: UnsafeMutablePointer<ifaddrs>? = firstAddr
		while let current = ptr {
			defer { ptr = current.pointee.ifa_next }
			let ifa = current.pointee
			guard let sa = ifa.ifa_addr,
				  String(cString: ifa.ifa_name) == iface else { continue }
			
			switch Int32(sa.pointee.sa_family) {
			case AF_INET:
				if ipv4 == nil { ipv4 = numericAddress(sa) }
			case AF_INET6:
				let addr = numericAddress(sa).replacingOccurrences(of: "%\(iface)", with: "")
				if ipv6 == nil || (ipv6!.hasPrefix("fe80") && !addr.hasPrefix("fe80")) {
					ipv6 = addr
				}
			default: break        // skips AF_LINK entries (the MAC-address rows)
			}
		}
		return (ipv4, ipv6)
	}
	
	nonisolated private static func numericAddress(_ sa: UnsafeMutablePointer<sockaddr>) -> String {
		var host = [CChar](repeating: 0, count: Int(NI_MAXHOST))
		guard getnameinfo(sa, socklen_t(sa.pointee.sa_len),
						  &host, socklen_t(host.count),
						  nil, 0, NI_NUMERICHOST) == 0 else { return "" }
		return String(cString: host)
	}
	
	nonisolated static func getDuplexModeAndNegotiatingSpeed(interface: String) -> String {
		runProcess("/usr/sbin/networksetup", args: ["-getmedia", interface])
	}
	
	nonisolated static func parseEthernetMedia(_ output: String) -> (speed: String?, duplex: String?) {
		for line in output.split(separator: "\n") {
			let line = line.trimmingCharacters(in: .whitespaces)
			guard line.hasPrefix("Active:") else { continue }
			
			let value = line.dropFirst("Active:".count).trimmingCharacters(in: .whitespaces)
			
			// "autoselect" (Wi-Fi), "none", error text
			guard let open = value.firstIndex(of: "<"),
				  let close = value.firstIndex(of: ">") else {
				return (speed: nil, duplex: nil)
			}
			
			let speed = value[value.startIndex..<open].trimmingCharacters(in: .whitespaces)
			let flags = value[value.index(after: open)..<close] // "full-duplex, flow-control"
			let duplex = flags.split(separator: ",").first
				.map { $0.trimmingCharacters(in: .whitespaces) }
			return (speed: speed, duplex: duplex)
		}
		return (speed: nil, duplex: nil)
	}
	
	func refreshMediaInfo() async {
		guard Date().timeIntervalSince(lastMediaRefresh) > 5 else { return }
		lastMediaRefresh = Date()
		
		let name = interfaceName
		guard name != "-" else {                      
			duplexMode = .unknown
			negotiatedSpeed = .unknown
			return
		}
		let output = await Task.detached(priority: .utility) {
			NetworkMonitor.getDuplexModeAndNegotiatingSpeed(interface: name)
		}.value
		let parsed = NetworkMonitor.parseEthernetMedia(output)
		duplexMode = duplexEnum(from: parsed.duplex)
		negotiatedSpeed = speedEnum(from: parsed.speed)
		
		if shouldNotifyHalfDuplex, duplexMode == .half, previousDuplex != .half {
			NotificationDispatcher.shared.notify(
				title: "Half-duplex detected",
				body: "The Ethernet link fell back to half-duplex. Double-check your converter or Ethernet cable.")
		}
		previousDuplex = duplexMode
		
		if  shouldNotifySpeedFallback, negotiatedSpeed != .unknown, previousSpeed != .unknown,
			negotiatedSpeed.bitsPerSecond < previousSpeed.bitsPerSecond {
			NotificationDispatcher.shared.notify(
				title: "Link speed downgraded",
				body: "\(interfaceName): \(previousSpeed.displayNegotiatingSpeed) → \(negotiatedSpeed.displayNegotiatingSpeed)")
		}
		previousSpeed = negotiatedSpeed
	}
	
	func refreshAddresses() {
		guard interfaceName != "-" else {
			ipv4Address = "-"
			ipv6Address = "-"
			return
		}
		let ips = NetworkMonitor.ipAddress(for: interfaceName)
		ipv4Address = ips.ipv4 ?? "-"
		ipv6Address = ips.ipv6 ?? "-"
	}
	
	func refreshGateway() async {
		guard Date().timeIntervalSince(lastMediaRefresh) > 5 else { return }
		
		guard isConnected == .connected else {
			gateway = "-"
			return
		}
		let output = await Task.detached(priority: .utility) {
			NetworkMonitor.runProcess("/sbin/route", args: ["-n", "get", "default"])
		}.value
		gateway = output.split(separator: "\n")
			.map { $0.trimmingCharacters(in: .whitespaces) }
			.first { $0.hasPrefix("gateway:") }?
			.dropFirst("gateway:".count)
			.trimmingCharacters(in: .whitespaces) ?? "-"
	}
	
	nonisolated private static func runProcess(_ executablePath: String, args: [String]) -> String {
		let process = Process()
		let pipe = Pipe()
		_ = Pipe()
		
		process.executableURL = URL(filePath: executablePath)
		process.arguments = args
		process.standardOutput = pipe
		process.standardError = FileHandle.nullDevice
		
		do {
			try process.run()
			DispatchQueue.global().asyncAfter(deadline: .now() + 5) {
				if process.isRunning {
					process.terminate()
				}
			}
			// drain stdout BEFORE waiting, so a full pipe can't deadlock
			let data = try pipe.fileHandleForReading.readToEnd() ?? Data()
			process.waitUntilExit()
			
			guard process.terminationStatus == 0 else { return "" }
			return String(data: data, encoding: .utf8) ?? ""
		} catch {
			return ""
		}
	}
}
extension NetworkMonitor {
	private var maxSamples: Int {
		max(20, Int(60.0 / graphInterval) + 10)
	}
	
	struct InterfaceByteCounts {
		let received: UInt64
		let sent: UInt64
	}
		
	private func getInterfaceByteCounts(for interfaceName: String) -> InterfaceByteCounts {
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
		
//	func startByteCounter() {
//		stopByteCounter() // guard against double-starting
//		byteCounterTimer = Timer.scheduledTimer(withTimeInterval: 1.0, repeats: true) { [weak self] _ in
//			MainActor.assumeIsolated {
//				guard let self, !self.interfaceName.isEmpty, self.interfaceName != "-" else { return }
//				let current = self.getInterfaceByteCounts(for: self.interfaceName)
//				if let last = self.lastByteCounts {
//					self.downloadRate = Double(current.received >= last.received ? current.received - last.received : current.received)
//					self.uploadRate = Double(current.sent >= last.sent ? current.sent - last.sent : current.sent)
//				}
//				self.lastByteCounts = current
//				
//				if self.isRecordingRates {
//					self.rateHistory.append(RateSample(date: .now, download: self.downloadRate, upload: self.uploadRate))
//					if self.rateHistory.count > self.maxSamples {
//						self.rateHistory.removeFirst()
//					}
//				}
//			}
//		}
//	}
	
	func startByteCounter(interval: TimeInterval? = nil, resetHistory: Bool = false) {
		let next = interval ?? graphInterval
		if byteCounterTimer != nil, next == graphInterval, !resetHistory { return }
		stopByteCounter(keepRates: true)
		graphInterval = next
		if resetHistory { rateHistory.removeAll(); lastByteCounts = nil }
		byteCounterTimer = Timer.scheduledTimer(withTimeInterval: next, repeats: true) { [weak self] _ in
			MainActor.assumeIsolated {
				guard let self, self.interfaceName != "-", !self.interfaceName.isEmpty else { return }
				let cur = self.getInterfaceByteCounts(for: self.interfaceName)
				if let last = self.lastByteCounts {
					self.downloadRate = Double(cur.received >= last.received ? cur.received - last.received : cur.received) / next
					self.uploadRate = Double(cur.sent >= last.sent ? cur.sent - last.sent : cur.sent) / next
				}
				self.lastByteCounts = cur
				// always append — no `if isRecordingRates` gate
				self.rateHistory.append(RateSample(date: .now, download: self.downloadRate, upload: self.uploadRate))
				if self.rateHistory.count > self.maxSamples { self.rateHistory.removeFirst() }
			}
		}
	}

	
	func setGraphInterval(_ interval: TimeInterval) {
		startByteCounter(interval: interval)
	}
		
//	func stopByteCounter() {
//		byteCounterTimer?.invalidate()
//		byteCounterTimer = nil
//		lastByteCounts = nil
//		downloadRate = 0
//		uploadRate = 0
//	}
	
	func stopByteCounter(keepRates: Bool = false) {
		byteCounterTimer?.invalidate()
		byteCounterTimer = nil
		if !keepRates {
			lastByteCounts = nil
			downloadRate = 0
			uploadRate = 0
		}
	}
}
	
extension NetworkMonitor {
	func duplexEnum(from raw: String?) -> DuplexMode {
		switch raw?.lowercased() {
		case "full-duplex":
			return .full
		case "half-duplex":
			return .half
		default:
			return .unknown
		}
	}
		
	func speedEnum(from raw: String?) -> NegotiatingSpeed {
		switch raw {
		case "10baseT":
			return .tenBaseT
		case "100baseTX":
			return .hundredBaseTX
		case "1000baseT":
			return .thousandBaseT
		case "2500baseT":
			return .twoPointFiveGBaseT
		case "5000baseT":
			return .fiveGBaseT
		case "10Gbase-T":
			return .tenGBaseT
		default:
			return .unknown
		}
	}
}
	
extension NetworkMonitor {
	func snapshot() -> NetworkInfo {
		NetworkInfo(
			connectionType: connectionType,
			isConnected: isConnected,
			ipv4Address: ipv4Address,
			ipv6Address: ipv6Address,
			gateway: gateway,
			uploadBytes: uploadRate,
			downloadBytes: downloadRate,
			duplexMode: duplexMode,
			negotiatedSpeed: negotiatedSpeed
		)
	}
}

struct RateSample: Identifiable {
	let id = UUID()
	let date: Date
	let download: Double // bytes/sec
	let upload: Double
}
