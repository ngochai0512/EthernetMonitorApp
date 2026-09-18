//
//  RateSample.swift
//  Ethernet Monitor
//
//  One throughput sample (bytes/sec) for the live graph history.
//

import Foundation

struct RateSample: Identifiable {
	let id = UUID()
	let date: Date
	let download: Double // bytes/sec
	let upload: Double // bytes/sec
}
