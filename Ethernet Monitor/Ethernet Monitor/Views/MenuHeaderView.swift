//
//  MenuHeaderView.swift
//  Ethernet Monitor
//
//  Created by Ngọc Hải on 14/9/26.
//

import SwiftUI

struct MenuHeaderView: View {
	@Environment(\.openSettings) private var openSettings
    var body: some View {
		HStack {
			Text("Ethernet Monitor")
				.font(.headline)
			Spacer()
			Button {
				openSettings()
			} label: {
				Image(systemName: "gearshape")
			}
				.help("Settings")
			Button {
				NSApp.terminate(nil)
			} label: {
				Image(systemName: "power")
			}
				.help("Quit")
		}
		.buttonStyle(.borderless)
		.padding(.horizontal, 16)
		.padding(.vertical, 10)
    }
}

#Preview {
    MenuHeaderView()
		.frame(width: 200)
}
