//
//  DisconnectedView.swift
//  Ethernet Monitor
//
//  Empty state shown when the link is down.
//
//  Created by Ngọc Hải on 9/9/26.
//

import SwiftUI

struct DisconnectedView: View {
	var body: some View {
		ContentUnavailableView {
			Label("No Internet connection.", systemImage: "network.slash")
		} description: {
			Text("Plug in an Ethernet cable to see live stats.")
		}
	}
}

#Preview {
	DisconnectedView()
		.frame(width: 340, height: 200)
}
