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
	@AppStorage(AppStorageKeys.showRateGraph) private var showRateGraph = AppSettingsDefaults.showRateGraph

	var body: some View {
		// The MenuBarExtra window stays alive while hidden, so tear the
		// whole content down on close instead of retaining its views
		// and rendering caches until the next open.
		if networkMonitor.isPopoverVisible {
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
	}

	private var connectionDetails: some View {
		VStack {
			// Baseline-aligned columns, so a value that wraps still starts on
			// the label's line, and an 8-point rhythm between rows.
			Grid(alignment: .leadingFirstTextBaseline, horizontalSpacing: 16, verticalSpacing: 8) {
				GridRow {
					fieldLabel(Strings.cardStatus)
					StatusValue(status: networkMonitor.isConnected)
						.bold()
				}

				GridRow {
					fieldLabel(Strings.cardType)
					ConnectionTypeValue(type: networkMonitor.connectionType)
				}

				GridRow {
					fieldLabel(Strings.cardInterface)
					Text(networkMonitor.interfaceName)
				}

				GridRow {
					fieldLabel(Strings.cardAdapter)
					AdapterValue(
						transport: networkMonitor.ethernetTransport,
						hardwarePort: networkMonitor.hardwarePort
					)
				}

				GridRow {
					fieldLabel(Strings.fieldIPv4Address)
					AddressValue(value: networkMonitor.ipv4Address)
				}

				GridRow {
					fieldLabel(Strings.fieldIPv6Address)
					AddressValue(value: networkMonitor.ipv6Address)
				}

				GridRow {
					fieldLabel(Strings.cardGateway)
					AddressValue(value: networkMonitor.gateway)
				}

				GridRow {
					fieldLabel(Strings.cardDuplexMode)
					DuplexValue(mode: networkMonitor.duplexMode)
				}

				GridRow {
					fieldLabel(Strings.fieldNegotiatingSpeed)
					LinkSpeedValue(speed: networkMonitor.negotiatedSpeed)
				}

				GridRow {
					fieldLabel(Strings.cardLatency)
					HStack(spacing: 8) {
						PingSummaryValue(phase: networkMonitor.ping.phase)
						Spacer(minLength: 8)
						PingButton()
					}
				}

				// The graph below shows both rates; when it is off, show text.
				if !showRateGraph {
					GridRow {
						fieldLabel(Strings.cardDownload)
						RateValue(rate: networkMonitor.downloadRate)
					}

					GridRow {
						fieldLabel(Strings.cardUpload)
						RateValue(rate: networkMonitor.uploadRate)
					}
				}
			}

			if showRateGraph && networkMonitor.isPopoverVisible {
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
