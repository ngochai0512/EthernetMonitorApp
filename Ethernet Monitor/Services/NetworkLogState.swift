//
//  NetworkLogState.swift
//  Ethernet Monitor
//
//  Observable, bounded event log with background persistence.
//

import Foundation
import Observation
import os

@Observable
@MainActor
final class NetworkLogState {
	static let maximumEntries = 500

	private let store: any NetworkLogStoring
	private let saveQueue = DispatchQueue(label: "NetworkLogState.save")
	@ObservationIgnored private var isLoaded = false

	private(set) var entries: [NetworkLogEntry] = []

	private static let logger = Logger(subsystem: "EthernetMonitor", category: "NetworkLog")

	init(store: (any NetworkLogStoring)? = nil) {
		self.store = store ?? FileNetworkLogStore()
	}

	func load() async {
		guard !isLoaded else {
			return
		}
		let loaded = await store.load()
		// clear() may have won while the disk read was in flight.
		guard !isLoaded else {
			return
		}
		let pending = entries
		let merged = (pending + loaded).sorted { $0.date > $1.date }
		entries = Array(merged.prefix(Self.maximumEntries))
		isLoaded = true
		// Only write when an event arrived before the load finished.
		if !pending.isEmpty {
			persist()
		}
	}

	func append(_ event: NetworkLogEvent, level: NetworkLogLevel = .info, at date: Date = .now) {
		let entry = NetworkLogEntry(date: date, level: level, event: event)
		entries.insert(entry, at: 0)
		if entries.count > Self.maximumEntries {
			entries.removeLast(entries.count - Self.maximumEntries)
		}
		Self.mirror(entry)
		persist()
	}

	func clear() {
		entries.removeAll()
		// An explicit clear also cancels a load that has not landed yet.
		isLoaded = true
		persist()
	}

	private func persist() {
		guard isLoaded else {
			return
		}
		let snapshot = entries
		let store = self.store
		saveQueue.async {
			store.save(snapshot)
		}
	}

	/// Test seam: waits until every queued save has run.
	func waitForPendingSaves() async {
		await withCheckedContinuation { continuation in
			saveQueue.async {
				continuation.resume()
			}
		}
	}

	/// Mirrors the in-app trail to Console.app for after-the-fact debugging.
	private static func mirror(_ entry: NetworkLogEntry) {
		switch entry.level {
		case .info:
			logger.info("\(String(describing: entry.event), privacy: .public)")
		case .warning:
			logger.warning("\(String(describing: entry.event), privacy: .public)")
		case .error:
			logger.error("\(String(describing: entry.event), privacy: .public)")
		}
	}
}
