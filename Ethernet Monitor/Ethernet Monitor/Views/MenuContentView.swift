//
//  MenuContentView.swift
//  Ethernet Monitor
//
//  Created by Ngọc Hải on 25/8/26.
//

import SwiftUI

struct MenuContentView: View {
	@Environment(NetworkMonitor.self) private var networkMonitor
	@Environment(\.openSettings) private var openSettings
	@AppStorage(AppStorageKeys.showRateGraph) private var showRateGraph = true
	
    var body: some View {
		VStack {
			header
			if networkMonitor.isConnected == .connected {
				bento
			} else {
				DisconnectedView()
			}
		}
		.padding()
    }
	
	private var header: some View {
		HStack {
			Label("Ethernet Monitor", systemImage: "network").font(.headline)
			Spacer()
			Button {
				openSettings()
			} label: {
				Image(systemName: "gearshape")
			}
			Button {
				NSApp.terminate(nil)
			} label: {
				Image(systemName: "power")
			}
		}
		.buttonStyle(.borderless)
	}
	
	private var bento: some View {
		Grid {
			GridRow {
				BentoCard(title: "Status",
						  systemImage: networkMonitor.isConnected.statusSymbol,
						  tint: networkMonitor.isConnected.statusColor) {
					Text(networkMonitor.isConnected.displayStatus)
						.foregroundStyle(networkMonitor.isConnected.statusColor)
				}
				BentoCard(title: "Type", systemImage: networkMonitor.connectionType.typeIcon,
						  tint: networkMonitor.connectionType.tintColor) {
					Text(networkMonitor.connectionType.displayName)
				}
			}
			GridRow {
				BentoCard(title: "Download", systemImage: "arrow.down.circle.fill", tint: .green) {
					Text(networkMonitor.downloadRate.bandwidthText).font(.title3.bold().monospacedDigit())
				}
				BentoCard(title: "Upload", systemImage: "arrow.up.circle.fill", tint: .orange) {
					Text(networkMonitor.uploadRate.bandwidthText).font(.title3.bold().monospacedDigit())
				}
			}
			
			if showRateGraph {
				GridRow {
					BentoCard(title: "Live Rate",
							  systemImage: "chart.line.uptrend.xyaxis",
							  tint: .blue,
							  plain: true) {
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
					Text(networkMonitor.duplexMode.displayDuplexMode)
				}
				BentoCard(title: "Link Speed", systemImage: "gauge", tint: .purple) {
					Text(networkMonitor.negotiatedSpeed.displayNegotiatingSpeed)
				}
			}
			
		}
	}
}

#Preview {
    MenuContentView()
		.environment(NetworkMonitor())
		.frame(width: 500, height: 500)
}
