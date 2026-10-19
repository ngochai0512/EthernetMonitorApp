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
			// Baseline-aligned columns, so a value that wraps still starts on
			// the label's line, and an 8-point rhythm between rows.
			Grid(alignment: .leadingFirstTextBaseline, horizontalSpacing: 16, verticalSpacing: 8) {
				GridRow {
					fieldLabel("Status")
					StatusValue(status: networkMonitor.isConnected)
						.bold()
				}

				GridRow {
					fieldLabel("Type")
					ConnectionTypeValue(type: networkMonitor.connectionType)
				}

				GridRow {
					fieldLabel("Interface")
					Text(networkMonitor.interfaceName)
				}

				GridRow {
					fieldLabel("Adapter")
					AdapterValue(
						transport: networkMonitor.ethernetTransport,
						hardwarePort: networkMonitor.hardwarePort
					)
				}

				GridRow {
					fieldLabel("IPv4 Address")
					AddressValue(value: networkMonitor.ipv4Address)
				}

				GridRow {
					fieldLabel("IPv6 Address")
					AddressValue(value: networkMonitor.ipv6Address)
				}

				GridRow {
					fieldLabel("Gateway")
					AddressValue(value: networkMonitor.gateway)
				}

				GridRow {
					fieldLabel("Duplex Mode")
					DuplexValue(mode: networkMonitor.duplexMode)
				}

				GridRow {
					fieldLabel("Negotiating Speed")
					LinkSpeedValue(speed: networkMonitor.negotiatedSpeed)
				}

				// The graph below shows both rates; when it is off, show text.
				if !showRateGraph {
					GridRow {
						fieldLabel("Download")
						RateValue(rate: networkMonitor.downloadRate)
					}

					GridRow {
						fieldLabel("Upload")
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

	/// Row label: secondary, so the value beside it reads as the content.
	/// Rigid so the menu always reserves the label's full width.
	private func fieldLabel(_ title: String) -> some View {
		Text(title)
			.foregroundStyle(.secondary)
			.fixedSize(horizontal: true, vertical: false)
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
