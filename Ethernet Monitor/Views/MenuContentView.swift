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
	@AppStorage(AppStorageKeys.showRateGraph) private var showRateGraph = AppSettingsDefaults.showRateGraph

	var body: some View {
		// The MenuBarExtra window stays alive while hidden, so tear the
		// whole content down on close instead of retaining its views
		// and rendering caches until the next open.
		if networkMonitor.isPopoverVisible {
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
	}

	private var bento: some View {
		// Explicit 8-point gutters and top-leading cells: a value that wraps
		// pushes its own card, never its neighbours' labels.
		Grid(alignment: .topLeading, horizontalSpacing: 8, verticalSpacing: 8) {
			GridRow {
				BentoCard(title: Strings.cardStatus) {
					StatusValue(status: networkMonitor.isConnected)
				}
				BentoCard(title: Strings.cardType) {
					ConnectionTypeValue(type: networkMonitor.connectionType)
				}
			}

			if showRateGraph {
				GridRow {
					BentoCard(title: Strings.cardLiveRate) {
						// Built only while the popover is up: a retained off-screen
						// chart keeps its rendering caches alive for nothing.
						if networkMonitor.isPopoverVisible {
							RateGraphView()
						}
					}
					.gridCellColumns(2)
				}
			} else {
				// Graph off: show the live rates as text instead.
				GridRow {
					BentoCard(title: Strings.cardDownload, systemImage: "arrow.down.circle.fill", tint: .green) {
						RateValue(rate: networkMonitor.downloadRate)
					}
					BentoCard(title: Strings.cardUpload, systemImage: "arrow.up.circle.fill", tint: .orange) {
						RateValue(rate: networkMonitor.uploadRate)
					}
				}
			}

			GridRow {
				BentoCard(title: Strings.cardInterface) {
					Text(networkMonitor.interfaceName)
				}
				.gridCellColumns(2)
			}
			GridRow {
				BentoCard(title: Strings.cardAdapter, allowsWrap: true) {
					AdapterValue(
						transport: networkMonitor.ethernetTransport,
						hardwarePort: networkMonitor.hardwarePort
					)
				}
				.gridCellColumns(2)
			}
			GridRow {
				BentoCard(title: Strings.cardIPv4, allowsWrap: true) {
					Text(networkMonitor.ipv4Address)
				}
				BentoCard(title: Strings.cardGateway, allowsWrap: true) {
					Text(networkMonitor.gateway)
				}
			}
			GridRow {
				BentoCard(title: Strings.cardIPv6, allowsWrap: true) {
					Text(networkMonitor.ipv6Address) // Scope suffix already stripped.
				}
				.gridCellColumns(2) // Longest value gets the full row.
			}
			GridRow {
				BentoCard(title: Strings.cardDuplexMode) {
					DuplexValue(mode: networkMonitor.duplexMode)
				}
				BentoCard(title: Strings.cardLinkSpeed) {
					LinkSpeedValue(speed: networkMonitor.negotiatedSpeed)
				}
			}
			GridRow {
				PingCard()
					.gridCellColumns(2)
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
