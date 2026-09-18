//
//  MenuContentView.swift
//  Ethernet Monitor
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
		Grid {
			GridRow {
				BentoCard(title: "Status",
						  systemImage: networkMonitor.isConnected.statusSymbol,
						  tint: networkMonitor.isConnected.statusColor) {
					StatusValue(status: networkMonitor.isConnected)
				}
				BentoCard(title: "Type", systemImage: networkMonitor.connectionType.typeIcon,
						  tint: networkMonitor.connectionType.tintColor) {
					ConnectionTypeValue(type: networkMonitor.connectionType)
				}
			}
			GridRow {
				BentoCard(title: "Download", systemImage: "arrow.down.circle.fill", tint: .green) {
					RateValue(rate: networkMonitor.downloadRate).font(.title3.bold())
				}
				BentoCard(title: "Upload", systemImage: "arrow.up.circle.fill", tint: .orange) {
					RateValue(rate: networkMonitor.uploadRate).font(.title3.bold())
				}
			}
			
			if showRateGraph {
				GridRow {
				BentoCard(title: "Live Rate",
						  systemImage: "chart.line.uptrend.xyaxis",
						  tint: .blue) {
						RateGraphView()
					}
							  .gridCellColumns(2)
				}
			}
			
			GridRow {
				BentoCard(title: "Interface", systemImage: networkMonitor.connectionType.typeIcon, tint: networkMonitor.connectionType.tintColor) {
					Text("\(networkMonitor.interfaceName)")
				}.gridCellColumns(2)
			}
			GridRow {
				BentoCard(title: "IPv4", systemImage: "number", tint: .blue, allowsWrap: true) {
					Text(networkMonitor.ipv4Address)
				}
				BentoCard(title: "Gateway", systemImage: "arrow.triangle.branch", tint: .blue, allowsWrap: true) {
					Text(networkMonitor.gateway)
				}
			}
			GridRow {
				BentoCard(title: "IPv6", systemImage: "at", tint: .blue, allowsWrap: true) {
					Text(networkMonitor.ipv6Address)      // scope suffix already stripped by monitor
				}.gridCellColumns(2)                       // longest value → full-width row
			}
			GridRow {
				BentoCard(title: "Duplex Mode", systemImage: "arrow.left.arrow.right", tint: .purple) {
					DuplexValue(mode: networkMonitor.duplexMode)
				}
				BentoCard(title: "Link Speed", systemImage: "gauge", tint: .purple) {
					LinkSpeedValue(speed: networkMonitor.negotiatedSpeed)
				}
			}
			
		}
	}
}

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
