//
//  EthernetTransportProvider.swift
//  Ethernet Monitor
//
//  IOKit ancestry walk: is the link built-in, a USB adapter, or a dock?
//

import Foundation
import IOKit

protocol EthernetTransportProviding: Sendable {
	func transport(forInterface interface: String) async -> EthernetTransport
}

/// Walks the IORegistry on a detached task, so it is nonisolated rather than
/// inheriting the project's default MainActor isolation.
nonisolated struct SystemEthernetTransportProvider: EthernetTransportProviding {
	/// The registry walk is syscall-backed, so it runs off the main actor.
	nonisolated func transport(forInterface interface: String) async -> EthernetTransport {
		await Task.detached(priority: .utility) {
			Self.transport(forBSDName: interface)
		}.value
	}

	// MARK: - Registry walk

	/// Bounded, so a pathological registry can't spin here.
	private static let maxAncestorDepth = 40

	nonisolated static func transport(forBSDName name: String) -> EthernetTransport {
		guard !name.isEmpty, name != "-" else {
			return .unknown
		}
		guard let service = ethernetService(forBSDName: name) else {
			return .unknown
		}
		defer { IOObjectRelease(service) }

		var chain: [EthernetTransport.Ancestor] = []
		var current = service
		while chain.count < maxAncestorDepth {
			var parent: io_registry_entry_t = 0
			guard IORegistryEntryGetParentEntry(current, kIOServicePlane, &parent) == KERN_SUCCESS,
				  parent != 0 else {
				break
			}
			chain.append(describe(parent))
			// Parents come back +1 retained; the original service belongs to the caller.
			if current != service {
				IOObjectRelease(current)
			}
			current = parent
		}
		if current != service {
			IOObjectRelease(current)
		}

		return EthernetTransport.classify(chain)
	}

	/// The backing class differs by driver — kext NICs register as
	/// `IOEthernetInterface`/`IONetworkInterface`, DriverKit NICs as
	/// `IOUserNetworkEthernet` — so try each and keep the one matching `BSD Name`.
	private static func ethernetService(forBSDName name: String) -> io_registry_entry_t? {
		let classNames = ["IOEthernetInterface", "IOUserNetworkEthernet", "IONetworkInterface"]
		for className in classNames {
			guard let matching = IOServiceMatching(className) else {
				continue
			}

			var iterator: io_iterator_t = 0
			guard IOServiceGetMatchingServices(kIOMainPortDefault, matching, &iterator) == KERN_SUCCESS else {
				continue
			}
			defer { IOObjectRelease(iterator) }

			var candidate = IOIteratorNext(iterator)
			while candidate != 0 {
				// The matching entry is returned +1 retained; the caller releases it.
				if stringProperty(candidate, "BSD Name") == name {
					return candidate
				}
				IOObjectRelease(candidate)
				candidate = IOIteratorNext(iterator)
			}
		}
		return nil
	}

	private static func describe(_ entry: io_registry_entry_t) -> EthernetTransport.Ancestor {
		EthernetTransport.Ancestor(
			className: className(entry),
			usbVendor: stringProperty(entry, "USB Vendor Name"),
			usbProduct: stringProperty(entry, "USB Product Name"),
			usbDeviceClass: intProperty(entry, "bDeviceClass"),
			usbDeviceSpeed: intProperty(entry, "Device Speed")
		)
	}

	private static func className(_ entry: io_registry_entry_t) -> String {
		var name = [CChar](repeating: 0, count: 128)
		guard IOObjectGetClass(entry, &name) == KERN_SUCCESS else {
			return ""
		}
		return String(cString: name)
	}

	private static func stringProperty(_ entry: io_registry_entry_t, _ key: String) -> String? {
		guard let value = IORegistryEntryCreateCFProperty(entry, key as CFString, kCFAllocatorDefault, 0)?
			.takeRetainedValue() else {
			return nil
		}
		return value as? String
	}

	private static func intProperty(_ entry: io_registry_entry_t, _ key: String) -> Int? {
		guard let value = IORegistryEntryCreateCFProperty(entry, key as CFString, kCFAllocatorDefault, 0)?
			.takeRetainedValue() else {
			return nil
		}
		return (value as? NSNumber)?.intValue
	}
}
