//
//  UsageHistoryStore.swift
//  Ethernet Monitor
//
//  Local-only persistence for the usage recap.
//

import Foundation
import os

protocol UsageHistoryStoring: Sendable {
	func load() async -> UsageHistory
	func save(_ history: UsageHistory) async
}

/// One JSON file in Application Support. Small and bounded by retention, so a
/// whole-file rewrite is cheaper than a database.
struct FileUsageHistoryStore: UsageHistoryStoring {
	let fileURL: URL

	private static let logger = Logger(
		subsystem: Bundle.main.bundleIdentifier ?? "Ethernet Monitor",
		category: "UsageHistoryStore"
	)

	init(fileURL: URL = FileUsageHistoryStore.defaultFileURL()) {
		self.fileURL = fileURL
	}

	static func defaultFileURL() -> URL {
		let base = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask).first
			?? URL(fileURLWithPath: NSTemporaryDirectory())
		let directory = base.appendingPathComponent("Ethernet Monitor", isDirectory: true)
		return directory.appendingPathComponent("usage-history.json")
	}

	func load() async -> UsageHistory {
		let url = fileURL
		// The read is the slow part, so it runs detached; decoding stays on
		// the caller's actor with the model's own conformance.
		let read = await Task.detached(priority: .utility) { () -> (Data?, String?) in
			do {
				return (try Data(contentsOf: url), nil)
			} catch let error as CocoaError where error.code == .fileReadNoSuchFile {
				// First launch: no recap yet.
				return (nil, nil)
			} catch {
				return (nil, error.localizedDescription)
			}
		}.value

		if let message = read.1 {
			Self.logger.error(
				"Could not read usage history at \(url.path, privacy: .public): \(message, privacy: .public)"
			)
			return UsageHistory()
		}
		guard let data = read.0 else {
			return UsageHistory()
		}
		do {
			return try Self.decoder.decode(UsageHistory.self, from: data)
		} catch {
			Self.logger.error(
				"Could not decode usage history at \(url.path, privacy: .public): \(error.localizedDescription, privacy: .public)"
			)
			return UsageHistory()
		}
	}

	func save(_ history: UsageHistory) async {
		let data: Data
		do {
			data = try Self.encoder.encode(history)
		} catch {
			Self.logger.error(
				"Could not encode usage history: \(error.localizedDescription, privacy: .public)"
			)
			return
		}

		let url = fileURL
		let message = await Task.detached(priority: .utility) { () -> String? in
			do {
				try FileManager.default.createDirectory(
					at: url.deletingLastPathComponent(),
					withIntermediateDirectories: true
				)
				try data.write(to: url, options: .atomic)
				return nil
			} catch {
				return error.localizedDescription
			}
		}.value

		if let message {
			Self.logger.error(
				"Could not save usage history at \(url.path, privacy: .public): \(message, privacy: .public)"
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
