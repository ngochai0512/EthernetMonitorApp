//
//  Ethernet_MonitorUITests.swift
//  Ethernet MonitorUITests
//
//  NOTE: UI test bundles cannot import Swift Testing
//  (`Testing` is aliased to `_Testing_Unavailable` for this target),
//  so UI tests stay on XCTest while unit tests use Swift Testing.
//

import XCTest

final class Ethernet_MonitorUITests: XCTestCase {
	private var app: XCUIApplication!

	@MainActor
	override func setUpWithError() throws {
		continueAfterFailure = false
		app = XCUIApplication()
		app.launchArguments += ["-ApplePersistenceIgnoreState", "YES"]
	}

	@MainActor
	override func tearDownWithError() throws {
		// Wait for termination so the next test never races a quitting instance.
		if app.state != .notRunning {
			app.terminate()
			_ = app.wait(for: .notRunning, timeout: 10)
		}
		app = nil
	}

	// MARK: - Launch (smoke)

	@MainActor
	func testAppLaunchesAndStaysRunning() throws {
		app.launch()
		XCTAssertTrue(
			app.state == .runningForeground || app.state == .runningBackground,
			"Unexpected app state: \(app.state.rawValue)"
		)
	}

	@MainActor
	func testRelaunchIsStable() throws {
		app.launch()
		XCTAssertNotEqual(app.state, .notRunning)
		app.terminate()
		XCTAssertTrue(app.wait(for: .notRunning, timeout: 5))

		app.launch()
		XCTAssertNotEqual(app.state, .notRunning)
	}

	@MainActor
	func testScreenshotIsNonEmpty() throws {
		app.launch()
		XCTAssertFalse(app.screenshot().pngRepresentation.isEmpty)
	}

	// MARK: - Settings window

	@MainActor
	private func openSettings() throws -> XCUIElement {
		launchAndActivate()
		let appMenu = app.menuBars.menuBarItems["Ethernet Monitor"]
		XCTAssertTrue(appMenu.waitForExistence(timeout: 20))
		let item = appMenu.menus.menuItems["Settings…"]
		XCTAssertTrue(item.waitForExistence(timeout: 10))
		item.click()
		// NOTE: the Settings title follows the selected pane, and a menu-bar
		// app has no other windows — so the first window IS Settings.
		// (firstMatch snapshots at access time, so poll the query count.)
		_ = expectation(
			for: NSPredicate(format: "count > 0"),
			evaluatedWith: app.windows,
			handler: nil
		)
		waitForExpectations(timeout: 20, handler: nil)
		XCTAssertGreaterThan(app.windows.count, 0, "Settings window never appeared")
		return app.windows.firstMatch
	}

	/// Launch and settle: wait until the process is alive before driving
	/// the menu bar, so AX queries don't race app startup under load.
	@MainActor
	private func launchAndActivate() {
		app.launch()
		let deadline = Date().addingTimeInterval(20)
		while app.state == .notRunning && Date() < deadline {
			RunLoop.main.run(until: Date().addingTimeInterval(0.2))
		}
		app.activate()
	}

	@MainActor
	func testSettingsSidebarListsAllPanes() throws {
		let settings = try openSettings()
		for pane in ["General", "Appearance", "Updates", "Glossary", "About"] {
			XCTAssertTrue(
				settings.staticTexts[pane].waitForExistence(timeout: 10),
				"Missing sidebar pane: \(pane)"
			)
		}
	}

	@MainActor
	func testGeneralPaneContent() throws {
		let settings = try openSettings()
		// Scope to the sidebar: the detail title duplicates the name.
		settings.outlineRows.staticTexts["General"].click()
		XCTAssertTrue(settings.staticTexts["Start at login"].waitForExistence(timeout: 10))
		XCTAssertTrue(settings.staticTexts["Enable notifications"].waitForExistence(timeout: 10))
	}

	@MainActor
	func testAppearancePaneContent() throws {
		let settings = try openSettings()
		settings.outlineRows.staticTexts["Appearance"].click()
		XCTAssertTrue(settings.staticTexts["Menu Bar"].waitForExistence(timeout: 10))
		XCTAssertTrue(settings.staticTexts["Status Symbols"].waitForExistence(timeout: 10))
		XCTAssertTrue(settings.staticTexts["Menu Layout"].waitForExistence(timeout: 10))
		XCTAssertTrue(settings.staticTexts["Graph"].waitForExistence(timeout: 10))
	}

	@MainActor
	func testUpdatesPaneContent() throws {
		let settings = try openSettings()
		settings.outlineRows.staticTexts["Updates"].click()
		XCTAssertTrue(settings.staticTexts["Automatic Updates"].waitForExistence(timeout: 10))
		XCTAssertTrue(settings.staticTexts["Current version"].waitForExistence(timeout: 10))
		XCTAssertTrue(settings.buttons["Check now"].waitForExistence(timeout: 10))
	}

	@MainActor
	func testGlossaryPaneContent() throws {
		let settings = try openSettings()
		settings.outlineRows.staticTexts["Glossary"].click()
		XCTAssertTrue(settings.staticTexts["Speed & Rates"].waitForExistence(timeout: 10))
		XCTAssertTrue(settings.staticTexts["Mbps"].waitForExistence(timeout: 10))
		XCTAssertTrue(settings.staticTexts["Link Health"].waitForExistence(timeout: 10))
	}

	// MARK: - About window

	@MainActor
	func testAboutOpensViaAppMenu() throws {
		launchAndActivate()
		let appMenu = app.menuBars.menuBarItems["Ethernet Monitor"]
		XCTAssertTrue(appMenu.waitForExistence(timeout: 20))
		let aboutItem = appMenu.menus.menuItems["About Ethernet Monitor"]
		XCTAssertTrue(aboutItem.waitForExistence(timeout: 10))
		aboutItem.click()

		let about = app.windows["About Ethernet Monitor"]
		XCTAssertTrue(about.waitForExistence(timeout: 20))
		XCTAssertTrue(about.staticTexts["Ethernet Monitor"].waitForExistence(timeout: 10))
	}
}
