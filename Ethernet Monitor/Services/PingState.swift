//
//  PingState.swift
//  Ethernet Monitor
//
//  Observable on-demand ping state and its result callback.
//

import Foundation
import Observation

@Observable
@MainActor
final class PingState {
	enum Phase: Equatable {
		case idle
		case running
		case finished(PingResult)
	}

	private let service: any PingProviding
	@ObservationIgnored private var task: Task<Void, Never>?

	private(set) var phase: Phase = .idle
	private(set) var lastRun: Date?

	/// Reports every completed run so the facade can record it.
	@ObservationIgnored var onResult: ((String, PingResult) -> Void)?

	init(service: (any PingProviding)? = nil) {
		self.service = service ?? SystemPingService()
	}

	var isRunning: Bool {
		phase == .running
	}

	var lastResult: PingResult? {
		if case .finished(let result) = phase {
			return result
		}
		return nil
	}

	func start(host: String) {
		guard !isRunning else {
			return
		}
		task?.cancel()
		// Publish the running phase before the task gets a chance to run, so
		// the button and card update in the same frame as the tap.
		phase = .running
		task = Task { [weak self] in
			await self?.perform(host: host)
		}
	}

	/// Runs one ping and publishes the outcome; tests await this directly.
	func perform(host: String) async {
		phase = .running
		let result = await service.ping(host)
		guard !Task.isCancelled else {
			return
		}
		phase = .finished(result)
		lastRun = .now
		onResult?(host, result)
	}

	func reset() {
		task?.cancel()
		task = nil
		phase = .idle
		lastRun = nil
	}

	/// Test seam: waits for the in-flight run to finish.
	func waitForRun() async {
		await task?.value
	}
}
