//
//  MenuContentView.swift
//  Ethernet Monitor
//
//  Bento-grid menu popover: status, rates, graph, and link details.
//
//  Created by Ngọc Hải on 25/8/26.
//

import SwiftUI

struct MenuContentView: View {
	@Environment(NetworkMonitor.self) private var networkMonitor
	@AppStorage(AppStorageKeys.showRateGraph) private var showRateGraph = true
	
    var body: some View {
		VStack {
			MenuHeaderView()
			if networkMonitor.isConnected == .connected {
				bento
			} else {
				DisconnectedView()
			}
		}
		.padding()
    }
	
	private var bento: some View {
		// Explicit 8-point gutters and top-leading cells: a value that wraps
		// pushes its own card, never its neighbours' labels.
		Grid(alignment: .topLeading, horizontalSpacing: 8, verticalSpacing: 8) {
			GridRow {
				BentoCard(title: "Status") {
					StatusValue(status: networkMonitor.isConnected)
				}
				BentoCard(title: "Type") {
					ConnectionTypeValue(type: networkMonitor.connectionType)
				}
			}
			
			if showRateGraph {
				GridRow {
					BentoCard(title: "Live Rate") {
						RateGraphView()
					}
					.gridCellColumns(2)
				}
			} else {
				// Graph off: show the live rates as text instead.
				GridRow {
					BentoCard(title: "Download", systemImage: "arrow.down.circle.fill", tint: .green) {
						RateValue(rate: networkMonitor.downloadRate)
					}
					BentoCard(title: "Upload", systemImage: "arrow.up.circle.fill", tint: .orange) {
						RateValue(rate: networkMonitor.uploadRate)
					}
				}
			}
			
			GridRow {
				BentoCard(title: "Interface") {
					Text("\(networkMonitor.interfaceName)")
				}
				.gridCellColumns(2)
			}
			GridRow {
				BentoCard(title: "Adapter", allowsWrap: true) {
					AdapterValue(
						transport: networkMonitor.ethernetTransport,
						hardwarePort: networkMonitor.hardwarePort
					)
				}
				.gridCellColumns(2)
			}
			GridRow {
				BentoCard(title: "IPv4", allowsWrap: true) {
					Text(networkMonitor.ipv4Address)
				}
				BentoCard(title: "Gateway", allowsWrap: true) {
					Text(networkMonitor.gateway)
				}
			}
			GridRow {
				BentoCard(title: "IPv6", allowsWrap: true) {
					Text(networkMonitor.ipv6Address) // Scope suffix already stripped.
				}
				.gridCellColumns(2) // Longest value gets the full row.
			}
			GridRow {
				BentoCard(title: "Duplex Mode") {
					DuplexValue(mode: networkMonitor.duplexMode)
				}
				BentoCard(title: "Link Speed") {
					LinkSpeedValue(speed: networkMonitor.negotiatedSpeed)
				}
			}
			
		}
	}
}

#if DEBUG
#Preview("Connected") {
    MenuContentView()
		.environment(PreviewMonitors.connected())
		.frame(width: 600, height: 600)
}

#Preview("Disconnected") {
	MenuContentView()
		.environment(PreviewMonitors.disconnected())
		.frame(width: 340, height: 300)
}
#endif
