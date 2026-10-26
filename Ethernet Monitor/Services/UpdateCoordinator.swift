//
//  UpdateCoordinator.swift
//  Ethernet Monitor
//
//  Observable facade over the updater so views and commands share one state.
//

import Foundation
import Observation

@Observable
@MainActor
final class UpdateCoordinator {
	private let controller: any UpdateControlling

	private(set) var automaticallyChecksForUpdates: Bool
	private(set) var automaticallyDownloadsUpdates: Bool
	private(set) var canCheckForUpdates: Bool
	private(set) var lastUpdateCheckDate: Date?
	private(set) var status: UpdateStatus

	init(controller: any UpdateControlling) {
		self.controller = controller
		automaticallyChecksForUpdates = controller.automaticallyChecksForUpdates
		automaticallyDownloadsUpdates = controller.automaticallyDownloadsUpdates
		canCheckForUpdates = controller.canCheckForUpdates
		lastUpdateCheckDate = controller.lastUpdateCheckDate
		status = controller.status

		controller.onChange = { [weak self] in
			self?.refresh()
		}
	}

	func setAutomaticallyChecksForUpdates(_ value: Bool) {
		controller.automaticallyChecksForUpdates = value
		refresh()
	}

	func setAutomaticallyDownloadsUpdates(_ value: Bool) {
		controller.automaticallyDownloadsUpdates = value
		refresh()
	}

	func checkForUpdates() {
		controller.checkForUpdates()
		refresh()
	}

	func betaChannelChanged() {
		controller.resetUpdateCycleAfterShortDelay()
	}

	private func refresh() {
		automaticallyChecksForUpdates = controller.automaticallyChecksForUpdates
		automaticallyDownloadsUpdates = controller.automaticallyDownloadsUpdates
		canCheckForUpdates = controller.canCheckForUpdates
		lastUpdateCheckDate = controller.lastUpdateCheckDate
		status = controller.status
	}
}
