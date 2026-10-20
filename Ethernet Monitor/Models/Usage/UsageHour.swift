//
//  UsageHour.swift
//  Ethernet Monitor
//
//  One local hour's transferred bytes; feeds the peak-hour highlight.
//

import Foundation

nonisolated struct UsageHour: Codable, Equatable, Identifiable, Sendable {
	let hour: Date
	var downloaded: UInt64
	var uploaded: UInt64

	var id: Date {
		hour
	}

	var total: UInt64 {
		downloaded + uploaded
	}

	init(hour: Date, downloaded: UInt64 = 0, uploaded: UInt64 = 0) {
		self.hour = hour
		self.downloaded = downloaded
		self.uploaded = uploaded
	}
}
