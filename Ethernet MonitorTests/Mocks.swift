//
//  Mocks.swift
//  Ethernet MonitorTests
//
//  Test doubles: path monitor, notifier, and byte providers.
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
	func counts(for interface: String) async -> InterfaceByteCounts { counts }
}

/// Mutable box for @Sendable stub closures.
final class SendableBox<T>: @unchecked Sendable {
	var value: T
	init(_ value: T) { self.value = value }
}

/// Settings whose hand-off flag can change mid-test, as the toggle would.
final class MutableAppSettings: AppSettingsProviding, @unchecked Sendable {
	private let lock = NSLock()
	private var disableWiFi = false

	init(disableWiFiOnEthernet: Bool = false) {
		self.disableWiFi = disableWiFiOnEthernet
	}

	func setDisableWiFiOnEthernet(_ value: Bool) {
		lock.withLock {
			disableWiFi = value
		}
	}

	var disableWiFiOnEthernet: Bool {
		lock.withLock {
			disableWiFi
		}
	}

	// The hand-off reads only the flag above; the rest stay at their defaults.
	var enableNotifications: Bool { false }
	var notifyConnection: Bool { false }
	var notifyHalfDuplex: Bool { false }
	var notifySpeedFallback: Bool { false }
	var shouldNotifyConnection: Bool { false }
	var shouldNotifyHalfDuplex: Bool { false }
	var shouldNotifySpeedFallback: Bool { false }
	var graphInterval: TimeInterval { 0.5 }
	var trackUsageHistory: Bool { false }
	var usageInterval: TimeInterval { 60 }
}

/// Wi-Fi radio stub: `poweredOn` nil means the Mac has no Wi-Fi hardware.
nonisolated final class MockWiFiController: WiFiControlling, @unchecked Sendable {
	private let lock = NSLock()
	private var powerState: Bool?
	private var calls: [Bool] = []
	/// Stands in for a change the system refuses.
	private var refusesChanges = false

	init(poweredOn: Bool? = true) {
		self.powerState = poweredOn
	}

	var poweredOn: Bool? {
		lock.lock()
		defer { lock.unlock() }
		return powerState
	}

	/// Every `setPowered` request, in order.
	var setPowerCalls: [Bool] {
		lock.lock()
		defer { lock.unlock() }
		return calls
	}

	/// Stands in for the user flipping Wi-Fi back on themselves.
	func simulateUserTurnedOn() {
		lock.lock()
		defer { lock.unlock() }
		powerState = true
	}

	/// Makes every change fail, as a denied request would.
	func refuseChanges() {
		lock.lock()
		defer { lock.unlock() }
		refusesChanges = true
	}

	/// Lets changes succeed again.
	func stopRefusingChanges() {
		lock.lock()
		defer { lock.unlock() }
		refusesChanges = false
	}

	func isPoweredOn() async -> Bool? {
		poweredOn
	}

	func setPowered(_ on: Bool) async -> WiFiPowerResult {
		setPoweredSynchronously(on)
	}

	nonisolated func setPoweredSynchronously(_ on: Bool) -> WiFiPowerResult {
		lock.withLock {
			guard powerState != nil else {
				return .noWiFiHardware
			}
			guard !refusesChanges else {
				return .failed
			}
			powerState = on
			calls.append(on)
			return .changed
		}
	}
}

/// Transport stub: every interface resolves to `result`, recording what was asked.
final class MockEthernetTransportProvider: EthernetTransportProviding, @unchecked Sendable {
	private let lock = NSLock()
	private let result: EthernetTransport
	private var requested: [String] = []

	init(result: EthernetTransport = .unknown) {
		self.result = result
	}

	var requestedInterfaces: [String] {
		lock.withLock {
			requested
		}
	}

	func transport(forInterface interface: String) async -> EthernetTransport {
		lock.withLock {
			requested.append(interface)
		}
		return result
	}
}

/// Ownership stub: in-memory stand-in for the persisted flag.
final class MockHandoffOwnership: HandoffOwnershipStoring, @unchecked Sendable {
	private let lock = NSLock()
	private var owned: Bool

	init(hasDisabledWiFi: Bool = false) {
		self.owned = hasDisabledWiFi
	}

	/// True while the hand-off is holding the radio off.
	var didDisableWiFi: Bool {
		lock.withLock {
			owned
		}
	}

	func hasDisabledWiFi() -> Bool {
		lock.withLock {
			owned
		}
	}

	func setHasDisabledWiFi(_ value: Bool) {
		lock.withLock {
			owned = value
		}
	}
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
	func counts(for interface: String) async -> InterfaceByteCounts {
		received += step
		sent += step / 2
		return InterfaceByteCounts(received: received, sent: sent)
	}
}

/// In-memory usage store: no disk, and every save can be inspected.
nonisolated struct MockUsageHistoryStore: UsageHistoryStoring {
	private final class State: @unchecked Sendable {
		let lock = NSLock()
		var stored: UsageHistory
		var saves = 0

		init(history: UsageHistory) {
			self.stored = history
		}
	}

	private let state: State

	init(history: UsageHistory = UsageHistory()) {
		state = State(history: history)
	}

	var history: UsageHistory {
		state.lock.withLock {
			state.stored
		}
	}

	var saveCount: Int {
		state.lock.withLock {
			state.saves
		}
	}

	func load() async -> UsageHistory {
		state.lock.withLock {
			state.stored
		}
	}

	func save(_ history: UsageHistory) {
		state.lock.withLock {
			state.stored = history
			state.saves += 1
		}
	}
}

// MARK: - Mock doubles

/// Fixed settings for tests.
struct MockAppSettings: AppSettingsProviding {
	var enableNotifications = false
	var notifyConnection = false
	var notifyHalfDuplex = false
	var notifySpeedFallback = false
	var graphInterval: TimeInterval = 0.5
	var disableWiFiOnEthernet = false
	var trackUsageHistory = false
	var usageInterval: TimeInterval = 60

	var shouldNotifyConnection: Bool { enableNotifications && notifyConnection }
	var shouldNotifyHalfDuplex: Bool { enableNotifications && notifyHalfDuplex }
	var shouldNotifySpeedFallback: Bool { enableNotifications && notifySpeedFallback }
}

struct MockGatewayProvider: GatewayProviding {
	let gateway: String

	func fetch() async -> String {
		gateway
	}

	func parse(_ output: String) -> String {
		gateway
	}
}

struct MockMediaInfoProvider: MediaInfoProviding {
	let result: MediaInfo

	init(speed: NegotiatingSpeed = .unknown, duplex: DuplexMode = .unknown, hardwarePort: String? = nil) {
		result = MediaInfo(speed: speed, duplex: duplex, hardwarePort: hardwarePort)
	}

	func fetch(interface: String) async -> MediaInfo {
		result
	}

	func parse(_ output: String) -> (speed: String?, duplex: String?, hardwarePort: String?) {
		(nil, nil, nil)
	}

	func duplexEnum(from raw: String?) -> DuplexMode {
		.unknown
	}

	func speedEnum(from raw: String?) -> NegotiatingSpeed {
		.unknown
	}
}

struct MockInterfaceAddressProvider: InterfaceAddressProviding {
	let ipv4: String?
	let ipv6: String?

	func ipAddress(for interface: String) async -> (ipv4: String?, ipv6: String?) {
		(ipv4, ipv6)
	}
}

nonisolated struct MockProcessRunner: ProcessRunning {
	let stub: @Sendable (String, [String]) -> ProcessResult

	/// Convenience for the common "successful output" case.
	init(_ stub: @escaping @Sendable (String, [String]) -> String) {
		self.stub = { path, args in
			ProcessResult(output: stub(path, args), exitCode: 0, didTimeOut: false)
		}
	}

	init(result: @escaping @Sendable (String, [String]) -> ProcessResult) {
		self.stub = result
	}

	func run(_ executablePath: String, args: [String]) async -> ProcessResult {
		stub(executablePath, args)
	}
}

@MainActor
final class MockUpdateController: UpdateControlling {
	var automaticallyChecksForUpdates: Bool {
		didSet { onChange?() }
	}

	var automaticallyDownloadsUpdates: Bool {
		didSet { onChange?() }
	}

	var canCheckForUpdates: Bool {
		didSet { onChange?() }
	}

	var lastUpdateCheckDate: Date? {
		didSet { onChange?() }
	}

	var status: UpdateStatus {
		didSet { onChange?() }
	}

	var onChange: (() -> Void)?

	private(set) var checkCount = 0
	private(set) var resetCount = 0

	init(
		automaticallyChecksForUpdates: Bool = false,
		automaticallyDownloadsUpdates: Bool = false,
		canCheckForUpdates: Bool = true,
		lastUpdateCheckDate: Date? = nil,
		status: UpdateStatus = .idle
	) {
		self.automaticallyChecksForUpdates = automaticallyChecksForUpdates
		self.automaticallyDownloadsUpdates = automaticallyDownloadsUpdates
		self.canCheckForUpdates = canCheckForUpdates
		self.lastUpdateCheckDate = lastUpdateCheckDate
		self.status = status
	}

	func checkForUpdates() {
		checkCount += 1
		status = .checking
	}

	func resetUpdateCycleAfterShortDelay() {
		resetCount += 1
	}
}

// MARK: - State doubles

/// Sampler stub: records policy calls and lets a test publish rates.
@MainActor
final class MockThroughputSampler: ThroughputSampling {
	var downloadRate = 0.0
	var uploadRate = 0.0
	var rateHistory: [RateSample] = []
	var isRunning = false
	var onUpdate: (() -> Void)?

	private(set) var requestedInterfaces: [String] = []
	private(set) var starts: [(interval: TimeInterval, resetHistory: Bool)] = []
	private(set) var stops: [Bool] = []
	private(set) var resetCount = 0

	func setInterface(_ name: String) {
		requestedInterfaces.append(name)
	}

	func resetRates() {
		resetCount += 1
		downloadRate = 0
		uploadRate = 0
	}

	func start(interval: TimeInterval?, resetHistory: Bool) {
		starts.append((interval ?? 0, resetHistory))
		isRunning = true
	}

	func stop(keepRates: Bool) {
		stops.append(keepRates)
		isRunning = false
		if !keepRates {
			downloadRate = 0
			uploadRate = 0
		}
	}

	func emit() {
		onUpdate?()
	}
}

/// Recorder stub: records policy calls and lets a test publish history.
@MainActor
final class MockUsageTracker: UsageTracking {
	var history = UsageHistory()
	var isRunning = false
	var onChange: (() -> Void)?

	private(set) var requestedInterfaces: [String] = []
	private(set) var starts: [TimeInterval] = []
	private(set) var stops: [Bool] = []
	private(set) var clears = 0
	private(set) var loads = 0

	func load() async {
		loads += 1
		onChange?()
	}

	func setInterface(_ name: String) {
		requestedInterfaces.append(name)
	}

	func start(interval: TimeInterval?) {
		starts.append(interval ?? 0)
		isRunning = true
	}

	func stop(flush: Bool) {
		stops.append(flush)
		isRunning = false
	}

	func clear() {
		clears += 1
		history = UsageHistory()
		onChange?()
	}

	func emit() {
		onChange?()
	}
}
