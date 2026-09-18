//
//  NetworkValueViews.swift
//  Ethernet Monitor
//
//  Shared value presentations used by both menu layouts (bento + list),
//  so display-string/color pairings change in exactly one place.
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

/// "Ethernet"/"Wi-Fi"/… in its type tint.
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

/// Live throughput ("12.4 Mbps"), tabular digits; font set by caller.
struct RateValue: View {
	let rate: Double // bytes/sec

	var body: some View {
		Text(rate.bandwidthText)
			.monospacedDigit()
	}
}
