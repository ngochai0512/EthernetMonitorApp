//
//  NetworkValueViews.swift
//  Ethernet Monitor
//
//  Value presentations shared by both menu layouts, so each
//  display-string/color pairing changes in exactly one place.
//  Layout-specific styling (fonts, weight) stays at the call site.
//

import SwiftUI

/// "Connected"/"Disconnected" in its status color.
struct StatusValue: View {
	let status: Status

	var body: some View {
		Text(status.displayStatus)
			.foregroundStyle(status.statusColor)
	}
}

/// "Ethernet"/"Cellular"/… in its type tint.
struct ConnectionTypeValue: View {
	let type: ConnectionType

	var body: some View {
		Text(type.displayName)
			.foregroundStyle(type.tintColor)
	}
}

/// Raw address string, selectable for copy/paste.
struct AddressValue: View {
	let value: String

	var body: some View {
		Text(value)
			.textSelection(.enabled)
			// An address is one token: it has no break opportunity, so the
			// menu widens to fit it rather than ending it in an ellipsis.
			.fixedSize(horizontal: true, vertical: false)
	}
}

/// "Full-duplex"/… (no tint — both layouts render it neutrally).
struct DuplexValue: View {
	let mode: DuplexMode

	var body: some View {
		Text(mode.displayDuplexMode)
	}
}

/// "1 Gbps"/… (no tint — both layouts render it neutrally).
struct LinkSpeedValue: View {
	let speed: NegotiatingSpeed

	var body: some View {
		Text(speed.displayNegotiatingSpeed)
	}
}

/// Adapter row: the device's own name when the registry gave us one, otherwise
/// the hardware port networksetup reported (no tint — rendered neutrally).
struct AdapterValue: View {
	let transport: EthernetTransport
	let hardwarePort: String

	var body: some View {
		Text(transport.adapterLabel(fallbackPort: hardwarePort))
			// Port and vendor names run long; wrap them rather than cutting
			// the path speed off the end.
			.fixedSize(horizontal: false, vertical: true)
	}
}

/// Live throughput ("12.4 Mbps"), tabular digits; font set by caller.
struct RateValue: View {
	let rate: Double // bytes/sec

	var body: some View {
		Text(rate.bandwidthText)
			.monospacedDigit()
	}
}
