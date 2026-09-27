//
//  TerminologyPane.swift
//  Ethernet Monitor
//
//  Glossary of every networking and app term used in the menus.
//
//  Created by Ngọc Hải on 18/9/26.
//

import SwiftUI

// One glossary entry: the term plus a one-or-two-line explanation.
private struct TermRow: View {
	let term: String
	let definition: String

	var body: some View {
		VStack(alignment: .leading, spacing: 2) {
			Text(term)
				.font(.body.weight(.semibold))
			Text(definition)
				.font(.callout)
				.foregroundStyle(.secondary)
		}
		.padding(.vertical, 2)
		.accessibilityElement(children: .combine)
		.accessibilityLabel(term)
		.accessibilityValue(definition)
	}
}

struct TerminologyPane: View {
	var body: some View {
		Form {
			Section("Speed & Rates") {
				TermRow(
					term: "Mbps",
					definition: "Megabits per second. Speeds here are bits, not bytes — divide by 8 for megabytes."
				)
				TermRow(
					term: "Download / Upload",
					definition: "Current throughput in each direction, smoothed so the numbers don't flicker."
				)
				TermRow(
					term: "Live Rate graph",
					definition: "Recent download/upload history on one shared scale, so both lines stay comparable."
				)
				TermRow(
					term: "Update speed",
					definition: "How often rates are sampled. Faster feels smoother but wakes the CPU more often."
				)
			}
			Section("Connection") {
				TermRow(
					term: "Status",
					definition: "Whether the active path can reach the internet right now."
				)
				TermRow(
					term: "Type",
					definition: "The kind of active interface: Ethernet, Wi-Fi, cellular, or Other for virtual links like VPNs and bridges."
				)
				TermRow(
					term: "Interface",
					definition: "The physical port in use, e.g. en7. USB adapters get higher numbers than built-in ports."
				)
				TermRow(
					term: "IPv4 / IPv6 Address",
					definition: "This Mac's addresses on the local network. IPv6 scope suffixes are stripped for readability."
				)
				TermRow(
					term: "Gateway",
					definition: "Your router's address on this network. Traffic to the internet leaves through here."
				)
			}
			Section("Link Health") {
				TermRow(
					term: "Duplex Mode",
					definition: "Full means both directions at once. Half means taking turns — usually a faulty cable, adapter, or converter."
				)
				TermRow(
					term: "Link Speed",
					definition: "The speed agreed with your router or switch, from 10 Mbps up to 10 Gbps. A drop means the link downgraded."
				)
			}
			Section("Menu Bar") {
				TermRow(
					term: "Icon mode",
					definition: "Shows only the status icon. The icon picker applies in this mode alone."
				)
				TermRow(
					term: "Metrics mode",
					definition: "Shows live rates as text instead of the icon, in full (12.4 Mbps) or compact (12M) format."
				)
				TermRow(
					term: "Status Symbols",
					definition: "The icon set used for the menu-bar icon in icon mode."
				)
			}
			Section("Alerts") {
				TermRow(
					term: "Connect / disconnect",
					definition: "Notifies when the link goes up or down, naming the interface involved."
				)
				TermRow(
					term: "Half-duplex detected",
					definition: "Warns when the link falls back to half-duplex. Check the cable, adapter, or converter."
				)
				TermRow(
					term: "Link speed fallback",
					definition: "Warns when the negotiated speed drops below its previous value, e.g. 1 Gbps → 100 Mbps."
				)
			}
		}
		.formStyle(.grouped)
		.navigationTitle("Glossary")
	}
}

#Preview {
	TerminologyPane()
		.frame(width: 480, height: 600)
}
