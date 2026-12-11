//
//  NetworkLogTests.swift
//  Ethernet MonitorTests
//
//  Bounded event list, clear behavior, and tolerant persistence.
//

import Foundation
import Testing
@testable import Ethernet_Monitor

@Suite("Network Log")
struct NetworkLogTests {
	@Test @MainActor func appendKeepsNewestFirstAndPersists() async {
		let store = MockNetworkLogStore()
		let state = NetworkLogState(store: store)
		await state.load()

		state.append(
			.connected(type: .ethernet, interface: "en0"),
			at: Date(timeIntervalSince1970: 10)
		)
		state.append(
			.disconnected(interface: "en0"),
			level: .warning,
			at: Date(timeIntervalSince1970: 20)
		)
		await state.waitForPendingSaves()

		#expect(state.entries.count == 2)
		#expect(state.entries.first?.event == .disconnected(interface: "en0"))
		#expect(state.entries.first?.level == .warning)
		#expect(store.saveCount == 2)
		#expect(store.entries.first?.event == .disconnected(interface: "en0"))
	}

	@Test @MainActor func keepsOnlyTheNewestEntries() async {
		let state = NetworkLogState(store: MockNetworkLogStore())

		for index in 0..<(NetworkLogState.maximumEntries + 5) {
			state.append(
				.connected(type: .ethernet, interface: "en\(index)"),
				at: Date(timeIntervalSince1970: TimeInterval(index))
			)
		}

		#expect(state.entries.count == NetworkLogState.maximumEntries)
		// Oldest five fell off the end; index 5 is now the last survivor.
		#expect(state.entries.last?.event == .connected(type: .ethernet, interface: "en5"))
	}

	@Test @MainActor func clearEmptiesAndPersists() async {
		let store = MockNetworkLogStore()
		let state = NetworkLogState(store: store)
		await state.load()
		state.append(.wifiHandoffFailed, level: .error)
		await state.waitForPendingSaves()

		state.clear()
		await state.waitForPendingSaves()

		#expect(state.entries.isEmpty)
		#expect(store.entries.isEmpty)
	}

	@Test @MainActor func preLoadAppendsSurviveTheMerge() async {
		let existing = NetworkLogEntry(
			date: Date(timeIntervalSince1970: 5),
			level: .info,
			event: .disconnected(interface: "en0")
		)
		let store = MockNetworkLogStore(entries: [existing])
		let state = NetworkLogState(store: store)

		state.append(
			.connected(type: .ethernet, interface: "en7"),
			at: Date(timeIntervalSince1970: 10)
		)
		await state.load()

		#expect(state.entries.count == 2)
		#expect(state.entries.first?.event == .connected(type: .ethernet, interface: "en7"))
		#expect(state.entries.last == existing)
	}

	@Test func fileStoreRoundTrips() async throws {
		let directory = FileManager.default.temporaryDirectory
			.appendingPathComponent(UUID().uuidString, isDirectory: true)
		defer {
			// Best-effort cleanup; a leftover temp file is harmless.
			try? FileManager.default.removeItem(at: directory)
		}
		let store = FileNetworkLogStore(
			fileURL: directory.appendingPathComponent("network-log.json")
		)
		let entries = [
			NetworkLogEntry(
				date: Date(timeIntervalSince1970: 100),
				level: .info,
				event: .connected(type: .ethernet, interface: "en0")
			)
		]

		store.save(entries)
		let loaded = await store.load()

		#expect(loaded == entries)
	}

	@Test func fileStoreSkipsAnUnknownEvent() async throws {
		let directory = FileManager.default.temporaryDirectory
			.appendingPathComponent(UUID().uuidString, isDirectory: true)
		defer {
			// Best-effort cleanup; a leftover temp file is harmless.
			try? FileManager.default.removeItem(at: directory)
		}
		let url = directory.appendingPathComponent("network-log.json")
		let store = FileNetworkLogStore(fileURL: url)
		let valid = NetworkLogEntry(
			date: Date(timeIntervalSince1970: 50),
			level: .info,
			event: .disconnected(interface: "en0")
		)
		store.save([valid])

		// Splice in an entry from a hypothetical newer build.
		var raw = try #require(
			JSONSerialization.jsonObject(with: Data(contentsOf: url)) as? [[String: Any]]
		)
		raw.insert(
			[
				"id": UUID().uuidString,
				"date": 0,
				"level": "info",
				"event": ["futureEvent": [String: Any]()]
			],
			at: 0
		)
		try JSONSerialization.data(withJSONObject: raw).write(to: url, options: .atomic)

		let loaded = await store.load()

		#expect(loaded.count == 1)
		#expect(loaded.first?.event == .disconnected(interface: "en0"))
	}

	@Test func pingResultDecodesWithoutOptionalKeys() throws {
		let data = Data(#"{"sent":3,"received":2,"minimumMilliseconds":1.5}"#.utf8)
		let result = try JSONDecoder().decode(PingResult.self, from: data)

		#expect(result.averageMilliseconds == nil)
		#expect(result.maximumMilliseconds == nil)
		#expect(result.failure == nil)
		#expect(result.received == 2)
	}
}
