//
//  NetworkIcon.swift
//  Ethernet Monitor
//
//  Menu-bar icon set: asset names, SF Symbol fallback, and picker labels.
//
//  Created by Ngọc Hải on 11/9/26.
//

import Foundation
import SwiftUI
import AppKit

enum NetworkIcon: String, CaseIterable, Identifiable {
	case cloud = "cloud"
	case device = "device"
	case globe = "globe"
	case server = "server"
	case cable = "cable"
	
	var id: String { rawValue }
	
	var isSystemSymbol: Bool {
		self == .cable
	}
	
	func systemName(for connected: Bool) -> String {
		switch self {
		case .cable:
			return connected ? "cable.connector" : "cable.connector.slash"
		default:
			return "network"
		}
	}
	
	func assetName(for connected: Bool) -> String {
		switch self {
		case .server:
			return connected ? "server-network" : "server-network-off"
		case .cloud:
			return connected ? "cloud" : "cloud-off"
		case .device:
			return connected ? "device" : "device-off"
		case .globe:
			return connected ? "globe-outline-badged" : "globe-outline-alerted"
		case .cable:
			return connected ? "cable.connector" : "cable.connector.slash"
		}
	}
	
	var displayLabel: String {
		switch self {
			case .cloud: 
				return "Cloud"
			case .device:
				return "Device"
			case .globe:
				return "Globe"
			case .server:
				return "Server"
			case .cable:
				return "Cable"
		}
	}
	
	// Template asset when available, system symbol otherwise.
	func image(for connected: Bool) -> Image {
		if isSystemSymbol {
			return Image(systemName: systemName(for: connected))
		}

		// Assets render as Template, so no AppKit tinting copy is needed.
		if NSImage(named: assetName(for: connected)) != nil {
			return Image(assetName(for: connected))
		}

		return Image(systemName: "network")
	}
}
