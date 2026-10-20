//
//  UsagePeak.swift
//  Ethernet Monitor
//
//  Fastest download and upload rates ever sampled, with when they happened.
//

import Foundation

nonisolated struct UsagePeak: Codable, Equatable, Sendable {
	var downloadRate: Double // bytes/sec
	var downloadAt: Date?
	var uploadRate: Double // bytes/sec
	var uploadAt: Date?

	static let empty = UsagePeak(
		downloadRate: 0,
		downloadAt: nil,
		uploadRate: 0,
		uploadAt: nil
	)

	var hasValues: Bool {
		downloadRate > 0 || uploadRate > 0
	}
}
