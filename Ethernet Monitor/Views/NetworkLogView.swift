//
//  NetworkLogView.swift
//  Ethernet Monitor
//
//  Window listing the recorded link, hand-off, and ping events.
//

import SwiftUI

struct NetworkLogView: View {
	@Environment(NetworkMonitor.self) private var networkMonitor
	@State private var isConfirmingClear = false

	var body: some View {
		VStack(spacing: 0) {
			content
			Divider()
			footer
		}
		.frame(minWidth: 460, minHeight: 360)
		.alert(Strings.networkLogClearQuestion, isPresented: $isConfirmingClear) {
			Button(Strings.networkLogClear, role: .destructive) {
				networkMonitor.log.clear()
			}
			Button(Strings.cancel, role: .cancel) {}
		} message: {
			Text(Strings.networkLogClearMessage)
		}
	}

	private var content: some View {
		Group {
			if networkMonitor.log.entries.isEmpty {
				ContentUnavailableView(
					Strings.networkLogEmpty,
					systemImage: "list.bullet.rectangle"
				)
			} else {
				List(networkMonitor.log.entries) { entry in
					NetworkLogRow(entry: entry)
				}
				.listStyle(.inset)
			}
		}
		.frame(maxWidth: .infinity, maxHeight: .infinity)
	}

	private var footer: some View {
		HStack {
			Text(Strings.networkLogRetention(NetworkLogState.maximumEntries))
				.font(.caption)
				.foregroundStyle(.secondary)
			Spacer()
			Button(Strings.networkLogClear) {
				isConfirmingClear = true
			}
			.disabled(networkMonitor.log.entries.isEmpty)
		}
		.padding(12)
	}
}

private struct NetworkLogRow: View {
	let entry: NetworkLogEntry

	var body: some View {
		HStack(alignment: .firstTextBaseline, spacing: 10) {
			Image(systemName: entry.level.symbol)
				.foregroundStyle(entry.level.tint)
				.accessibilityHidden(true)
			Text(Strings.networkLogMessage(entry.event))
				.fixedSize(horizontal: false, vertical: true)
			Spacer(minLength: 8)
			Text(
				entry.date,
				format: .dateTime.month(.abbreviated).day().hour().minute().second()
			)
				.font(.caption)
				.foregroundStyle(.secondary)
				.monospacedDigit()
		}
		.padding(.vertical, 3)
		.accessibilityElement(children: .combine)
	}
}

private extension NetworkLogLevel {
	var symbol: String {
		switch self {
		case .info:
			return "info.circle.fill"
		case .warning:
			return "exclamationmark.triangle.fill"
		case .error:
			return "xmark.octagon.fill"
		}
	}

	var tint: Color {
		switch self {
		case .info:
			return .secondary
		case .warning:
			return .orange
		case .error:
			return .red
		}
	}
}

#if DEBUG
#Preview("Network log") {
	NetworkLogView()
		.environment(PreviewMonitors.connected())
		.frame(width: 560, height: 420)
}
#endif
