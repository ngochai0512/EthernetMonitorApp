//
//  NetworkView.swift
//  Ethernet Monitor
//
//  Created by Ngọc Hải on 16/8/26.
//

import SwiftUI

struct NetworkInfoView: View {
	@Environment(NetworkMonitor.self) private var networkMonitor
	@AppStorage(AppStorageKeys.showRateGraph) private var showRateGraph = true
	
	var body: some View {
		connectionDetails
			.frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .center)
			.opacity(networkMonitor.isConnected == .disconnected ? 0.12 : 1)
			.overlay {
				if networkMonitor.isConnected == .disconnected {
					disconnectedOverlay
						.background(.ultraThinMaterial)
						.transition(.opacity.combined(with: .scale(scale: 0.96)))
				}
			}
			.animation(.easeInOut(duration: 0.25), value: networkMonitor.isConnected)
	}
	
	private var connectionDetails: some View {
		VStack {
			Grid(alignment: .leading, horizontalSpacing: 42) {
				GridRow {
					Text("Status")
					Text(networkMonitor.isConnected.displayStatus)
						.foregroundStyle(networkMonitor.isConnected.statusColor)
						.bold()
					
				}
				GridRow {
					Text("Type")
					Text(networkMonitor.connectionType.displayName)
						.foregroundStyle(networkMonitor.connectionType.tintColor)
				}
				GridRow {
					Text("Interface")
					Text(networkMonitor.interfaceName)
				}
				GridRow {
					Text("IPv4 Address")
					Text(networkMonitor.ipv4Address)
						.textSelection(.enabled)
				}
				GridRow {
					Text("IPv6 Address")
					Text(networkMonitor.ipv6Address)
						.textSelection(.enabled)
				}
				GridRow {
					Text("Gateway")
					Text(networkMonitor.gateway)
						.textSelection(.enabled)
				}
				GridRow {
					Text("Download")
					Text(networkMonitor.downloadRate.bandwidthText)
				}
				GridRow {
					Text("Upload")
					Text(networkMonitor.uploadRate.bandwidthText)
				}
				GridRow {
					Text("Duplex Mode")
					Text(networkMonitor.duplexMode.displayDuplexMode)
				}
				GridRow {
					Text("Negotiating Speed")
					Text(networkMonitor.negotiatedSpeed.displayNegotiatingSpeed)
				}
			}
			
			if showRateGraph {
				Divider()
				RateGraphView()
					.frame(maxWidth: .infinity, alignment: .leading)
			}
	}
		.padding()
}
	
	private var disconnectedOverlay: some View {
		ContentUnavailableView {
			Label("No Internet connection", systemImage: "network.slash")
		} description: {
			Text("Plug in an Ethernet cable or join a network \n to see live connection details.")
		}
	}
	
}

#Preview("Interface") {
    NetworkInfoView()
		.environment(NetworkMonitor())
        .frame(width: 500, height: 500)
}
