//
//  BentoCard.swift
//  Ethernet Monitor
//
//  Created by Ngọc Hải on 25/8/26.
//

import SwiftUI

struct BentoCard<Content: View>: View {
	let title: String
	let systemImage: String
	var tint: Color = .accentColor
	var allowsWrap: Bool = false
	var plain: Bool = false
	
	@ViewBuilder let content: Content
	
    var body: some View {
		VStack(alignment: .leading, spacing: 5) {
			Label(title, systemImage: systemImage)
				.font(.caption2.weight(.medium))
				.foregroundStyle(tint)
			content
				.font(.callout.bold())
				.lineLimit(allowsWrap ? nil : 1)
				.truncationMode(.middle)
				.minimumScaleFactor(0.6)
				.textSelection(.enabled)
		}
		.frame(maxWidth: .infinity, alignment: .leading)
		.padding(10)
		.background(RoundedRectangle(cornerRadius: 16).fill(.quinary))
	}
}

//#Preview("Live rate card") {
//	BentoCard(title: "Download", systemImage: "arrow.down.circle.fill", tint: .green) {
//		Text(9_421_312.bandwidthText)
//			.font(.title3.bold().monospacedDigit())
//	}
//	.frame(width: 158)
//	.padding()
//	.background(Color(nsColor: .windowBackgroundColor))
//}
//
//#Preview("Long address · wraps") {
//	BentoCard(title: "IPv6", systemImage: "at", tint: .blue, allowsWrap: true) {
//		Text("fe80::c2c:c35c:14a5:cab5")
//	}
//	.frame(width: 158)
//	.padding()
//	.background(Color(nsColor: .windowBackgroundColor))
//}
//
//#Preview("Panel context") {
//	VStack(spacing: 8) {
//		BentoCard(title: "Status",
//				  systemImage: "checkmark.circle.fill",
//				  tint: .green) {
//			Text("Connected").foregroundStyle(.green)
//		}
//		BentoCard(title: "Gateway", systemImage: "arrow.triangle.branch", tint: .blue, allowsWrap: true) {
//			Text("192.168.68.1")
//		}
//	}
//	.padding(12)
//	.frame(width: 340)
//	.background(Color(nsColor: .windowBackgroundColor))
//}
