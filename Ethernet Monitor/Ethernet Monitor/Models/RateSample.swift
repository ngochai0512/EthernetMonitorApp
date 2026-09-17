//
//  RateSample.swift
//  Ethernet Monitor
//
//  Created by Refactor on 17/9/26.
//

import Foundation

struct RateSample: Identifiable {
	let id = UUID()
	let date: Date
	let download: Double // bytes/sec
	let upload: Double
}
