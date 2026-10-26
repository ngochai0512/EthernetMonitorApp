//
//  UpdateStatus.swift
//  Ethernet Monitor
//
//  Observable state of the Sparkle update cycle.
//

import Foundation

enum UpdateStatus: Equatable {
	case idle
	case checking
	case upToDate
	case available(String)
	case downloading(String)
	case installing(String)
	case failed
}
