//
//  UpdateTests.swift
//  Ethernet MonitorTests
//
//  Channel policy and updater facade behavior.
//

import Foundation
import Testing
@testable import Ethernet_Monitor

@Suite("Updates")
@MainActor
struct UpdateTests {
	@Test func channelPolicyDefaultsToStableOnly() {
		#expect(UpdateChannelPolicy.allowedChannels(betaEnabled: false).isEmpty)
	}

	@Test func channelPolicyAddsBetaChannel() {
		#expect(UpdateChannelPolicy.allowedChannels(betaEnabled: true) == ["beta"])
	}

	@Test func noUpdateErrorIsNotAFailure() {
		let error = NSError(domain: "SUSparkleErrorDomain", code: 1001)
		#expect(UpdateErrorPolicy.isNoUpdate(error))
	}

	@Test func otherSparkleErrorsAreFailures() {
		let error = NSError(domain: "SUSparkleErrorDomain", code: 1002)
		#expect(!UpdateErrorPolicy.isNoUpdate(error))
	}

	@Test func coordinatorMirrorsInitialState() {
		let date = Date(timeIntervalSince1970: 100)
		let controller = MockUpdateController(
			automaticallyChecksForUpdates: true,
			automaticallyDownloadsUpdates: false,
			canCheckForUpdates: false,
			lastUpdateCheckDate: date,
			status: .available("1.1")
		)
		let coordinator = UpdateCoordinator(controller: controller)

		#expect(coordinator.automaticallyChecksForUpdates)
		#expect(!coordinator.automaticallyDownloadsUpdates)
		#expect(!coordinator.canCheckForUpdates)
		#expect(coordinator.lastUpdateCheckDate == date)
		#expect(coordinator.status == .available("1.1"))
	}

	@Test func coordinatorWritesSettingsThrough() {
		let controller = MockUpdateController()
		let coordinator = UpdateCoordinator(controller: controller)

		coordinator.setAutomaticallyChecksForUpdates(true)
		coordinator.setAutomaticallyDownloadsUpdates(true)

		#expect(controller.automaticallyChecksForUpdates)
		#expect(controller.automaticallyDownloadsUpdates)
		#expect(coordinator.automaticallyChecksForUpdates)
		#expect(coordinator.automaticallyDownloadsUpdates)
	}

	@Test func coordinatorForwardsManualCheck() {
		let controller = MockUpdateController()
		let coordinator = UpdateCoordinator(controller: controller)

		coordinator.checkForUpdates()

		#expect(controller.checkCount == 1)
		#expect(coordinator.status == .checking)
	}

	@Test func coordinatorRefreshesOnControllerChange() {
		let controller = MockUpdateController()
		let coordinator = UpdateCoordinator(controller: controller)

		controller.status = .upToDate
		controller.canCheckForUpdates = false

		#expect(coordinator.status == .upToDate)
		#expect(!coordinator.canCheckForUpdates)
	}

	@Test func betaToggleResetsUpdateCycle() {
		let controller = MockUpdateController()
		let coordinator = UpdateCoordinator(controller: controller)

		coordinator.betaChannelChanged()

		#expect(controller.resetCount == 1)
	}
}
