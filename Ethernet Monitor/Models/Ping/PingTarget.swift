//
//  PingTarget.swift
//  Ethernet Monitor
//
//  Resolves the Settings ping address, including gateway fallback and validation.
//

import Foundation

nonisolated enum PingTargetResolution: Equatable, Sendable {
	case gateway(String)
	case custom(String)
	case invalid
	case unavailable

	var host: String? {
		switch self {
		case .gateway(let host), .custom(let host):
			return host
		case .invalid, .unavailable:
			return nil
		}
	}
}

nonisolated enum PingTarget {
	static let maximumLength = 253

	private static let gatewayPlaceholder = "-"
	private static let allowedCharacters = CharacterSet(
		charactersIn: "abcdefghijklmnopqrstuvwxyzABCDEFGHIJKLMNOPQRSTUVWXYZ0123456789.-:%_"
	)

	/// Empty means "use the gateway"; a non-empty invalid value stays invalid
	/// instead of silently falling back to the gateway.
	static func resolve(configured raw: String, gateway: String) -> PingTargetResolution {
		let trimmed = raw.trimmingCharacters(in: .whitespacesAndNewlines)
		if !trimmed.isEmpty {
			return isValid(trimmed) ? .custom(trimmed) : .invalid
		}
		let fallback = gateway.trimmingCharacters(in: .whitespaces)
		guard !fallback.isEmpty, fallback != gatewayPlaceholder else {
			return .unavailable
		}
		return .gateway(fallback)
	}

	static func isValid(_ host: String) -> Bool {
		guard !host.isEmpty, host.count <= maximumLength else {
			return false
		}
		// A leading dash would be read as a ping option, not a host.
		guard !host.hasPrefix("-") else {
			return false
		}
		return host.unicodeScalars.allSatisfy { allowedCharacters.contains($0) }
	}
}
