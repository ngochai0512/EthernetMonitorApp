//
//  UpdateController.swift
//  Ethernet Monitor
//
//  Sparkle-backed updater behind a small testable protocol.
//

import Foundation
import Sparkle
import os

@MainActor
protocol UpdateControlling: AnyObject {
	var automaticallyChecksForUpdates: Bool { get set }
	var automaticallyDownloadsUpdates: Bool { get set }
	var canCheckForUpdates: Bool { get }
	var lastUpdateCheckDate: Date? { get }
	var status: UpdateStatus { get }
	var onChange: (() -> Void)? { get set }

	func checkForUpdates()
	func resetUpdateCycleAfterShortDelay()
}

enum UpdateChannelPolicy {
	static func allowedChannels(betaEnabled: Bool) -> Set<String> {
		betaEnabled ? ["beta"] : []
	}
}

enum UpdateErrorPolicy {
	/// Sparkle reports "no update found" as an abort after the user dismisses
	/// the up-to-date dialog; it is not a failure.
	static func isNoUpdate(_ error: Error) -> Bool {
		let nsError = error as NSError
		return nsError.domain == SUSparkleErrorDomain
			&& nsError.code == Int(SUError.noUpdateError.rawValue)
	}
}

@MainActor
final class SparkleUpdateController: NSObject, UpdateControlling, SPUUpdaterDelegate {
	private let defaults: UserDefaults
	private let logger = Logger(subsystem: "EthernetMonitor", category: "Updates")
	private var updaterController: SPUStandardUpdaterController!
	private var canCheckObservation: NSKeyValueObservation?

	var onChange: (() -> Void)?

	private(set) var canCheckForUpdates = false {
		didSet {
			onChange?()
		}
	}

	private(set) var lastUpdateCheckDate: Date? {
		didSet {
			onChange?()
		}
	}

	private(set) var status: UpdateStatus = .idle {
		didSet {
			onChange?()
		}
	}

	init(defaults: UserDefaults = .standard) {
		self.defaults = defaults
		super.init()

		updaterController = SPUStandardUpdaterController(
			startingUpdater: false,
			updaterDelegate: self,
			userDriverDelegate: nil
		)

		lastUpdateCheckDate = updaterController.updater.lastUpdateCheckDate
		canCheckForUpdates = updaterController.updater.canCheckForUpdates

		canCheckObservation = updaterController.updater.observe(
			\.canCheckForUpdates,
			options: [.initial, .new]
		) { [weak self] _, change in
			guard let value = change.newValue else {
				return
			}

			MainActor.assumeIsolated {
				self?.canCheckForUpdates = value
			}
		}

		updaterController.startUpdater()
	}

	var automaticallyChecksForUpdates: Bool {
		get {
			updaterController.updater.automaticallyChecksForUpdates
		}
		set {
			updaterController.updater.automaticallyChecksForUpdates = newValue
		}
	}

	var automaticallyDownloadsUpdates: Bool {
		get {
			updaterController.updater.automaticallyDownloadsUpdates
		}
		set {
			updaterController.updater.automaticallyDownloadsUpdates = newValue
		}
	}

	func checkForUpdates() {
		status = .checking
		updaterController.updater.checkForUpdates()
	}

	func resetUpdateCycleAfterShortDelay() {
		updaterController.updater.resetUpdateCycleAfterShortDelay()
	}

	func allowedChannels(for updater: SPUUpdater) -> Set<String> {
		UpdateChannelPolicy.allowedChannels(
			betaEnabled: defaults.bool(forKey: AppStorageKeys.beta)
		)
	}

	func updater(_ updater: SPUUpdater, didFindValidUpdate item: SUAppcastItem) {
		status = .available(item.displayVersionString)
		lastUpdateCheckDate = updater.lastUpdateCheckDate
	}

	func updaterDidNotFindUpdate(_ updater: SPUUpdater) {
		status = .upToDate
		lastUpdateCheckDate = updater.lastUpdateCheckDate
	}

	func updater(
		_ updater: SPUUpdater,
		willDownloadUpdate item: SUAppcastItem,
		with request: NSMutableURLRequest
	) {
		status = .downloading(item.displayVersionString)
	}

	func updater(_ updater: SPUUpdater, willInstallUpdate item: SUAppcastItem) {
		status = .installing(item.displayVersionString)
	}

	func updater(_ updater: SPUUpdater, didAbortWithError error: Error) {
		if UpdateErrorPolicy.isNoUpdate(error) {
			status = .upToDate
			lastUpdateCheckDate = updater.lastUpdateCheckDate
			return
		}

		logger.error("Update aborted: \(error.localizedDescription, privacy: .public)")
		status = .failed
		lastUpdateCheckDate = updater.lastUpdateCheckDate
	}

	func updater(
		_ updater: SPUUpdater,
		didFinishUpdateCycleFor updateCheck: SPUUpdateCheck,
		error: Error?
	) {
		lastUpdateCheckDate = updater.lastUpdateCheckDate

		guard status == .checking else {
			return
		}

		if let error, !UpdateErrorPolicy.isNoUpdate(error) {
			logger.error("Update cycle failed: \(error.localizedDescription, privacy: .public)")
			status = .failed
		} else {
			status = .upToDate
		}
	}
}
