//
//  NetworkLogStore.swift
//  Ethernet Monitor
//
//  Local-only JSON persistence for the network log.
//

import Foundation
import os

nonisolated protocol NetworkLogStoring: Sendable {
	func load() async -> [NetworkLogEntry]
	/// Writes synchronously; callers run it on a background queue.
	func save(_ entries: [NetworkLogEntry])
}

/// One JSON file in Application Support. The log is capped, so a whole-file
/// rewrite stays cheaper than a database.
nonisolated struct FileNetworkLogStore: NetworkLogStoring {
	let fileURL: URL

	private static let logger = Logger(
		subsystem: Bundle.main.bundleIdentifier ?? "Ethernet Monitor",
		category: "NetworkLogStore"
	)

	init(fileURL: URL = FileNetworkLogStore.defaultFileURL()) {
		self.fileURL = fileURL
	}

	static func defaultFileURL() -> URL {
		let base = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask).first
			?? URL(fileURLWithPath: NSTemporaryDirectory())
		let directory = base.appendingPathComponent("Ethernet Monitor", isDirectory: true)
		return directory.appendingPathComponent("network-log.json")
	}

	func load() async -> [NetworkLogEntry] {
		let url = fileURL
		// The read is the slow part, so it runs detached; decoding stays on
		// the caller's actor with the model's own conformance.
		let read = await Task.detached(priority: .utility) { () -> (Data?, String?) in
			do {
				return (try Data(contentsOf: url), nil)
			} catch let error as CocoaError where error.code == .fileReadNoSuchFile {
				// First launch: no log yet.
				return (nil, nil)
			} catch {
				return (nil, error.localizedDescription)
			}
		}.value

		if let message = read.1 {
			Self.logger.error(
				"Could not read network log at \(url.path, privacy: .public): \(message, privacy: .public)"
			)
			return []
		}
		guard let data = read.0 else {
			return []
		}
		do {
			return try Self.decoder.decode([LenientEntry].self, from: data).compactMap(\.entry)
		} catch {
			Self.logger.error(
				"Could not decode network log at \(url.path, privacy: .public): \(error.localizedDescription, privacy: .public)"
			)
			return []
		}
	}

	func save(_ entries: [NetworkLogEntry]) {
		let data: Data
		do {
			data = try Self.encoder.encode(entries)
		} catch {
			Self.logger.error(
				"Could not encode network log: \(error.localizedDescription, privacy: .public)"
			)
			return
		}

		do {
			try FileManager.default.createDirectory(
				at: fileURL.deletingLastPathComponent(),
				withIntermediateDirectories: true
			)
			try data.write(to: fileURL, options: .atomic)
		} catch {
			Self.logger.error(
				"Could not save network log at \(fileURL.path, privacy: .public): \(error.localizedDescription, privacy: .public)"
			)
		}
	}

	private static var encoder: JSONEncoder {
		let encoder = JSONEncoder()
		encoder.dateEncodingStrategy = .secondsSince1970
		return encoder
	}

	private static var decoder: JSONDecoder {
		let decoder = JSONDecoder()
		decoder.dateDecodingStrategy = .secondsSince1970
		return decoder
	}
}

/// A single unreadable entry (for example an event case from a newer build)
/// is skipped instead of discarding the whole history.
private nonisolated struct LenientEntry: Decodable {
	let entry: NetworkLogEntry?

	init(from decoder: Decoder) throws {
		// An event from a newer build shouldn't cost the rest of the log.
		entry = try? NetworkLogEntry(from: decoder)
	}
}
