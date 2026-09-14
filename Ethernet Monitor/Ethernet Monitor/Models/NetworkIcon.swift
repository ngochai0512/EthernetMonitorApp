//
//  Icon.swift
//  Ethernet Monitor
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
//	case refresh = "refresh"
	
	var id: String {rawValue}
	var isSystemSymbol: Bool {self == .cable}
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
	// helper to safely load SVG icons as a tinted/monochrome
	@MainActor func image(for connected: Bool) -> Image {
		if isSystemSymbol {
			return Image(systemName: systemName(for: connected))
		}
		if let ns = NSImage(named: assetName(for: connected)) { // load an asset from Assets.xcassets; works like UIImage on iOS
			ns.isTemplate = true // treat the image as template
			return Image(nsImage: ns)
		}
		return Image(systemName: "network") // fallback if imageset missing
	}
}
