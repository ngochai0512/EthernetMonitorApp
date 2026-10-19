//
//  BentoCard.swift
//  Ethernet Monitor
//
//  Titled stat card used by the bento grid.
//
//  Created by Ngọc Hải on 25/8/26.
//

import SwiftUI

struct BentoCard<Content: View>: View {
	let title: String
	/// Nil hides the glyph so the title stands alone.
	var systemImage: String? = nil
	var tint: Color = .accentColor
	var allowsWrap: Bool = false
	
	@ViewBuilder let content: Content
	
    var body: some View {
		VStack(alignment: .leading, spacing: 4) {
			header
				.font(.subheadline.weight(.medium))
			content
				.font(.body.weight(.semibold))
				// Two lines instead of shrinking: miniature type is not
				// readable, wrapping is.
				.lineLimit(allowsWrap ? 2 : 1)
				.truncationMode(.middle)
				.textSelection(.enabled)
		}
		.frame(maxWidth: .infinity, alignment: .leading)
		.padding(12)
		.background(RoundedRectangle(cornerRadius: 12, style: .continuous).fill(.quinary))
		// One stop for VoiceOver, reading "Status, Connected" rather than two.
		.accessibilityElement(children: .combine)
	}

	/// The caption is a name, not a state: keep its text in the secondary
	/// label color and let the glyph carry the tint, so the label stays
	/// legible in both appearances.
	@ViewBuilder
	private var header: some View {
		if let systemImage {
			Label {
				Text(title)
					.foregroundStyle(.secondary)
			} icon: {
				Image(systemName: systemImage)
					.foregroundStyle(tint)
			}
		} else {
			Text(title)
				.foregroundStyle(.secondary)
		}
	}
}

#Preview("Live rate card") {
	BentoCard(title: "Download", systemImage: "arrow.down.circle.fill", tint: .green) {
		Text(9_421_312.bandwidthText)
			.font(.title3.bold().monospacedDigit())
	}
	.frame(width: 158)
	.padding()
	.background(Color(nsColor: .windowBackgroundColor))
}

#Preview("Long address · wraps") {
	BentoCard(title: "IPv6", systemImage: "at", tint: .blue, allowsWrap: true) {
		Text("fe80::c2c:c35c:14a5:cab5")
	}
	.frame(width: 158)
	.padding()
	.background(Color(nsColor: .windowBackgroundColor))
}

#Preview("Panel context") {
	VStack(spacing: 8) {
		BentoCard(title: "Status",
				  systemImage: "checkmark.circle.fill",
				  tint: .green) {
			Text("Connected").foregroundStyle(.green)
		}
		BentoCard(title: "Gateway", systemImage: "arrow.triangle.branch", tint: .blue, allowsWrap: true) {
			Text("192.168.68.1")
		}
	}
	.padding(12)
	.frame(width: 340)
	.background(Color(nsColor: .windowBackgroundColor))
}
