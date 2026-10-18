//
//  EthernetTransportTests.swift
//  Ethernet MonitorTests
//
//  Transport classification from a synthetic IORegistry ancestry, plus the
//  adapter row's display text.
//

import Testing
@testable import Ethernet_Monitor

@Suite("EthernetTransport")
struct EthernetTransportTests {
	// MARK: - Helpers

	private func ancestor(
		_ className: String,
		vendor: String? = nil,
		product: String? = nil,
		deviceClass: Int? = nil
	) -> EthernetTransport.Ancestor {
		EthernetTransport.Ancestor(
			className: className,
			usbVendor: vendor,
			usbProduct: product,
			usbDeviceClass: deviceClass
		)
	}

	// MARK: - Classification

	@Test func directUSBAdapterIsNotADock() {
		// A USB NIC plugged straight into the host controller.
		let chain = [
			ancestor("IOUSBHostInterface"),
			ancestor("IOUSBHostDevice", vendor: "ASIX", product: "AX88179B", deviceClass: 0),
			ancestor("AppleUSBXHCI"),
		]
		let transport = EthernetTransport.classify(chain)
		#expect(transport.kind == .usbAdapter)
		#expect(transport.vendor == "ASIX")
		#expect(transport.product == "AX88179B")
	}

	@Test func usbAdapterBehindAHubIsADock() {
		let chain = [
			ancestor("IOUSBHostInterface"),
			ancestor("IOUSBHostDevice", vendor: "ASIX", product: "AX88179B", deviceClass: 0),
			ancestor("IOUSBHostDevice", product: "USB2.1 Hub", deviceClass: 9),
			ancestor("AppleUSBXHCI"),
		]
		#expect(EthernetTransport.classify(chain).kind == .dock)
	}

	@Test func usbAdapterBehindThunderboltIsADock() {
		let chain = [
			ancestor("IOUSBHostInterface"),
			ancestor("IOUSBHostDevice", product: "USB 10/100/1000 LAN"),
			ancestor("AppleUSBXHCI"),
			ancestor("IOThunderboltSwitch"),
		]
		#expect(EthernetTransport.classify(chain).kind == .dock)
	}

	@Test func builtInNICIsNotADock() {
		let chain = [
			ancestor("AppleIntelI210"),
			ancestor("IOPCIDevice"),
		]
		#expect(EthernetTransport.classify(chain).kind == .builtIn)
	}

	@Test func thunderboltAttachedNICWithoutUSB() {
		let chain = [
			ancestor("IOThunderboltSwitch"),
			ancestor("IOPlatformExpertDevice"),
		]
		#expect(EthernetTransport.classify(chain).kind == .thunderbolt)
	}

	@Test func unrelatedAncestryIsUnknown() {
		#expect(EthernetTransport.classify([]) == .unknown)
		#expect(EthernetTransport.classify([ancestor("SomethingElse")]) == .unknown)
	}

	@Test func hubClassWithoutUSBAncestryIsNotATransport() {
		// A hub device class alone says nothing about how the NIC is attached.
		#expect(EthernetTransport.classify([ancestor("SomethingElse", deviceClass: 9)]) == .unknown)
	}

	// MARK: - Adapter row text

	@Test func labelNamesTheDeviceAndItsClass() {
		let transport = EthernetTransport(kind: .usbAdapter, vendor: "ASIX", product: "AX88179B")
		#expect(transport.adapterLabel(fallbackPort: "USB 10/100/1000 LAN") == "ASIX AX88179B (USB adapter)")
	}

	@Test func labelFallsBackToTheHardwarePort() {
		// Nothing from the registry: show what networksetup named the port.
		#expect(EthernetTransport.unknown.adapterLabel(fallbackPort: "USB 10/100/1000 LAN") == "USB 10/100/1000 LAN")
	}

	@Test func labelNamesTheClassWhenTheDeviceIsAnonymous() {
		let transport = EthernetTransport(kind: .builtIn, vendor: nil, product: nil)
		#expect(transport.adapterLabel(fallbackPort: "Ethernet") == "Built-in")
	}

	@Test func labelUsesTheDeviceNameWhenTheClassIsUnknown() {
		let transport = EthernetTransport(kind: .unknown, vendor: "ASIX", product: "AX88179B")
		#expect(transport.adapterLabel(fallbackPort: "—") == "ASIX AX88179B")
	}

	@Test func labelIsADashWhenNothingIsKnown() {
		#expect(EthernetTransport.unknown.adapterLabel(fallbackPort: "-") == "—")
		#expect(EthernetTransport.unknown.adapterLabel(fallbackPort: "") == "—")
	}

	@Test func labelSkipsAnEmptyNamePart() {
		let transport = EthernetTransport(kind: .dock, vendor: nil, product: "TS4")
		#expect(transport.adapterLabel(fallbackPort: "—") == "TS4 (Dock)")
	}
}
