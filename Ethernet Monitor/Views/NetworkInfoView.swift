//
//  NetworkInfoView.swift
//  Ethernet Monitor
//
//  List-style menu popover: labeled rows plus the live graph.
//
//  Created by Ngọc Hải on 16/8/26.
//

import SwiftUI

struct NetworkInfoView: View {
	@Environment(NetworkMonitor.self) private var networkMonitor
	@AppStorage(AppStorageKeys.showRateGraph) private var showRateGraph = true
	
	var body: some View {
		VStack {
			MenuHeaderView()
			// Swap content (don't dim + overlay) so hidden rows leave the
			// accessibility tree and focus order, like MenuContentView.
			if networkMonitor.isConnected == .connected {
				connectionDetails
			} else {
				DisconnectedView()
			}
		}
		.animation(.easeInOut(duration: 0.25), value: networkMonitor.isConnected)
		.padding()
	}
	
	private var connectionDetails: some View {
		VStack {
			Grid(alignment: .leading, horizontalSpacing: 42) {
				GridRow {
					Text("Status")
					StatusValue(status: networkMonitor.isConnected)
						.bold()
				}
				
				GridRow {
					Text("Type")
					ConnectionTypeValue(type: networkMonitor.connectionType)
				}
				
				GridRow {
					Text("Interface")
					Text(networkMonitor.interfaceName)
				}
				
				GridRow {
					Text("Adapter")
					AdapterValue(
						transport: networkMonitor.ethernetTransport,
						hardwarePort: networkMonitor.hardwarePort
					)
				}
				
				GridRow {
					Text("IPv4 Address")
					AddressValue(value: networkMonitor.ipv4Address)
				}
				
				GridRow {
					Text("IPv6 Address")
					AddressValue(value: networkMonitor.ipv6Address)
				}
				
				GridRow {
					Text("Gateway")
					AddressValue(value: networkMonitor.gateway)
				}
			GridRow {
				Text("Duplex Mode")
				DuplexValue(mode: networkMonitor.duplexMode)
			}
				
			GridRow {
				Text("Negotiating Speed")
				LinkSpeedValue(speed: networkMonitor.negotiatedSpeed)
			}

			// The graph below shows both rates; when it is off, show text.
			if !showRateGraph {
				GridRow {
					Text("Download")
					RateValue(rate: networkMonitor.downloadRate)
				}

				GridRow {
					Text("Upload")
					RateValue(rate: networkMonitor.uploadRate)
				}
			}
		}
			
			if showRateGraph {
				Divider()
				RateGraphView()
					.frame(maxWidth: .infinity, alignment: .leading)
			}
		}
	}
}

#if DEBUG
#Preview("Connected") {
    NetworkInfoView()
		.environment(PreviewMonitors.connected())
}

#Preview("Disconnected") {
	NetworkInfoView()
		.environment(PreviewMonitors.disconnected())
}
#endif
