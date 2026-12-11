//
//  PingCard.swift
//  Ethernet Monitor
//
//  Latency card and shared ping button for both menu layouts.
//

import SwiftUI

struct PingCard: View {
	@Environment(NetworkMonitor.self) private var networkMonitor

	var body: some View {
		BentoCard(
			title: Strings.cardLatency,
			systemImage: "dot.radiowaves.left.and.right",
			tint: tintColor,
			allowsWrap: true,
			containsControls: true
		) {
			PingSummaryValue(phase: networkMonitor.ping.phase)
		} accessory: {
			PingButton()
		}
	}

	private var tintColor: Color {
		guard let result = networkMonitor.ping.lastResult else {
			return .blue
		}
		if result.failure != nil {
			return .red
		}
		return result.packetLoss > 0 ? .orange : .green
	}
}

/// The result line; the card supplies the typography.
struct PingSummaryValue: View {
	let phase: PingState.Phase

	var body: some View {
		switch phase {
		case .idle:
			Text(Strings.pingNotMeasured)
				.foregroundStyle(.secondary)
		case .running:
			Text(Strings.pingInProgress)
				.foregroundStyle(.secondary)
		case .finished(let result):
			Text(Strings.pingSummary(result))
				.foregroundStyle(result.succeeded ? Color.primary : Color.red)
		}
	}
}

struct PingButton: View {
	@Environment(NetworkMonitor.self) private var networkMonitor
	@AppStorage(AppStorageKeys.pingTarget) private var configuredTarget = AppSettingsDefaults.pingTarget

	var body: some View {
		Button {
			networkMonitor.runPing()
		} label: {
			if networkMonitor.ping.isRunning {
				ProgressView()
					.controlSize(.small)
			} else {
				Text(Strings.pingButton)
			}
		}
		.buttonStyle(.bordered)
		.controlSize(.small)
		.disabled(cannotPing || networkMonitor.ping.isRunning)
		.help(helpText)
		.accessibilityLabel(
			networkMonitor.ping.isRunning ? Strings.pingInProgress : Strings.pingButton
		)
	}

	private var resolution: PingTargetResolution {
		PingTarget.resolve(configured: configuredTarget, gateway: networkMonitor.gateway)
	}

	private var cannotPing: Bool {
		networkMonitor.isConnected != .connected || resolution.host == nil
	}

	private var helpText: String {
		switch resolution {
		case .custom(let host):
			return Strings.pingHostHelp(host)
		case .gateway(let host):
			return Strings.pingGatewayHelp(host)
		case .invalid:
			return Strings.pingInvalidTarget
		case .unavailable:
			return Strings.pingNoTarget
		}
	}
}

#if DEBUG
#Preview("Ping card") {
	PingCard()
		.environment(PreviewMonitors.connected())
		.padding()
		.frame(width: 340)
		.background(Color(nsColor: .windowBackgroundColor))
}
#endif
