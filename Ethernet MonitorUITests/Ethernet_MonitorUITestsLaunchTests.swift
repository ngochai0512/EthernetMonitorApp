//
//  Ethernet_MonitorUITestsLaunchTests.swift
//  Ethernet MonitorUITests
//
//  Launch capture per UI configuration (light/dark).
//

import XCTest

final class Ethernet_MonitorUITestsLaunchTests: XCTestCase {
	override class var runsForEachTargetApplicationUIConfiguration: Bool {
		true
	}

	override func setUpWithError() throws {
		continueAfterFailure = false
	}

	@MainActor
	func testLaunch() throws {
		let app = XCUIApplication()
		app.launchArguments += ["-ApplePersistenceIgnoreState", "YES"]
		app.launch()

		let attachment = XCTAttachment(screenshot: app.screenshot())
		attachment.name = "Launch Screen"
		attachment.lifetime = .keepAlways
		add(attachment)

		XCTAssertNotEqual(app.state, .notRunning)
		if app.state != .notRunning {
			app.terminate()
		}
	}
}
