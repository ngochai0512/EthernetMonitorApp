//
//  AboutView.swift
//  Ethernet Monitor
//
//  Created by Ngọc Hải on 28/8/26.
//

import SwiftUI

struct AboutView: View {
	var version: String { Bundle.main.infoDictionary?["CFBundleShortVersionString"] as? String ?? "—" }
	var buildNumber: String { Bundle.main.infoDictionary?["CFBundleVersion"] as? String ?? "—"}
	
    var body: some View {
		VStack(spacing: 16) {
			if let image = NSImage(named: "EthernetApp") {
				Image(nsImage: image)
					.resizable()
					.frame(width: 128, height: 128)
					.clipShape(RoundedRectangle(cornerRadius: 14))
			}
			
			Text("Ethernet Monitor")
				.font(.title2.bold())
			Text("Live Ethernet status, rates \n and link health for your Mac.")
				.font(.caption)
				.multilineTextAlignment(.center)
				.foregroundStyle(.secondary)
				.frame(maxWidth:250)
			Text("Version \(version) (\(buildNumber))")
			HStack(spacing: 16) {
				Link("GitHub", destination: URL(string: "https://github.com/ngochai0512")!)
				Text("Website")
			}
			Text("© 2026 Ngoc Hari")
				.font(.caption2)
				.foregroundStyle(.tertiary)
			Text("Crafted in Hanoi — fueled by coffee,\n built by a student.")
				.font(.caption2)
				.multilineTextAlignment(.center)
				.foregroundStyle(.secondary)
		}
		.padding(24)
        
    }
}

#Preview {
    AboutView()
		.frame(width: 500, height: 500)
}
