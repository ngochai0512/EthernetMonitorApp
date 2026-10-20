//
//  UsageDay.swift
//  Ethernet Monitor
//
//  One local day's transferred bytes and the fastest rate seen during it.
//

import Foundation

nonisolated struct UsageDay: Codable, Equatable, Identifiable, Sendable {
	let day: Date
	var downloaded: UInt64
	var uploaded: UInt64
	var peakDownload: Double // bytes/sec
	var peakUpload: Double // bytes/sec

	var id: Date {
		day
	}

	var total: UInt64 {
		downloaded + uploaded
	}

	init(
		day: Date,
		downloaded: UInt64 = 0,
		uploaded: UInt64 = 0,
		peakDownload: Double = 0,
		peakUpload: Double = 0
	) {
		self.day = day
		self.downloaded = downloaded
		self.uploaded = uploaded
		self.peakDownload = peakDownload
		self.peakUpload = peakUpload
	}
}
