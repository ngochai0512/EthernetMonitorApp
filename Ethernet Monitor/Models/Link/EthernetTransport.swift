//
//  EthernetTransport.swift
//  Ethernet Monitor
//
//  How the active link is attached: built-in, USB adapter, or dock.
//

import Foundation

/// How the active Ethernet link reaches the Mac, the device's own name when the
/// registry exposes one, and the speed that path supports.
///
/// `nonisolated`: the project defaults to MainActor isolation, but the IORegistry
/// walk runs off the main actor, so this type must be usable there.
nonisolated struct EthernetTransport: Equatable, Sendable {
	enum Kind: Equatable, Sendable {
		case builtIn
		case usbAdapter
		case dock
		case thunderbolt
		case unknown

		var displayName: String {
			switch self {
			case .builtIn:
				return "Built-in"
			case .usbAdapter:
				return "USB adapter"
			case .dock:
				return "Dock"
			case .thunderbolt:
				return "Thunderbolt"
			case .unknown:
				return "Unknown"
			}
		}
	}

	let kind: Kind
	let vendor: String?
	let product: String?

	/// The slowest USB link in the ancestry — the ceiling that path puts on the
	/// link, wherever the adapter's own limit sits. Nil for a built-in NIC, and
	/// for a USB device whose registry entry carries no speed.
	let pathSpeed: USBSpeed?

	/// Nothing known yet — the state before the registry has been read.
	static let unknown = EthernetTransport(kind: .unknown, vendor: nil, product: nil, pathSpeed: nil)

	/// One node of an interface's IORegistry ancestor chain, reduced to the
	/// facts the classifier needs. Plain data on purpose: the chain is built
	/// from IOKit by the provider, but classification stays testable without
	/// touching the registry.
	struct Ancestor: Equatable, Sendable {
		let className: String
		let usbVendor: String?
		let usbProduct: String?
		/// 9 is the USB hub class.
		let usbDeviceClass: Int?
		/// The node's `Device Speed` code, undecoded; nil on non-USB nodes.
		let usbDeviceSpeed: Int?
	}
}

// MARK: - Display

nonisolated extension EthernetTransport {
	/// Row text: the device's own name and class when the registry gave us one,
	/// otherwise the hardware port networksetup reported, then the speed the
	/// path supports, so a slow hub reads next to the negotiated speed.
	func adapterLabel(fallbackPort: String) -> String {
		let parts = [deviceLabel(fallbackPort: fallbackPort), pathSpeed?.displayName].compactMap { $0 }
		return parts.isEmpty ? "—" : parts.joined(separator: " · ")
	}

	/// What the adapter calls itself, or nil when nothing named it.
	private func deviceLabel(fallbackPort: String) -> String? {
		if let device = deviceName {
			return kind == .unknown ? device : "\(device) (\(kind.displayName))"
		}
		if kind != .unknown {
			return kind.displayName
		}
		let port = fallbackPort == "-" ? "" : fallbackPort
		return port.isEmpty ? nil : port
	}

	private var deviceName: String? {
		let parts = [vendor, product].compactMap { $0 }.filter { !$0.isEmpty }
		return parts.isEmpty ? nil : parts.joined(separator: " ")
	}
}

// MARK: - Classification

nonisolated extension EthernetTransport {
	/// Classifies from an IORegistry ancestor chain that is **nearest-first**:
	/// index 0 is the node directly above the network interface.
	static func classify(_ chain: [Ancestor]) -> EthernetTransport {
		guard !chain.isEmpty else {
			return .unknown
		}

		let isUSB = chain.contains { $0.className.hasPrefix("IOUSB") }
		let isThunderbolt = chain.contains { $0.className.contains("IOThunderboltSwitch") }
		let isBehindHub = chain.contains { $0.usbDeviceClass == 9 || $0.className.contains("Hub") }

		// A hub's `Device Speed` is the speed devices behind it reach, so the
		// slowest USB link caps the whole path — and an undecodable code says
		// nothing, so it is dropped rather than guessed at.
		let ceiling = chain
			.compactMap { $0.usbDeviceSpeed }
			.compactMap(USBSpeed.init(rawValue:))
			.min { $0.bitsPerSecond < $1.bitsPerSecond }

		if isUSB {
			// A USB NIC inside a dock usually sits behind the dock's own hub;
			// one behind a Thunderbolt chain arrived through a dock as well.
			let device = chain.first { $0.usbProduct != nil || $0.usbVendor != nil }
			let kind: Kind = (isBehindHub || isThunderbolt) ? .dock : .usbAdapter
			return EthernetTransport(
				kind: kind,
				vendor: device?.usbVendor,
				product: device?.usbProduct,
				pathSpeed: ceiling
			)
		}

		// A built-in NIC's ancestry never crosses a Thunderbolt switch, so one
		// turning up means the link came in over Thunderbolt. Scanning the whole
		// registry for a switch would be wrong instead: every Thunderbolt-capable
		// Mac carries its own controllers.
		if isThunderbolt {
			let device = chain.first { $0.usbProduct != nil || $0.usbVendor != nil }
			return EthernetTransport(
				kind: .thunderbolt,
				vendor: device?.usbVendor,
				product: device?.usbProduct,
				pathSpeed: ceiling
			)
		}

		let isPCIAttached = chain.contains {
			$0.className.contains("IOPCIDevice") || $0.className.contains("IOPlatformDevice")
		}
		guard isPCIAttached else {
			return .unknown
		}
		return EthernetTransport(kind: .builtIn, vendor: nil, product: nil, pathSpeed: nil)
	}
}
