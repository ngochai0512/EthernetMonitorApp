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
		// Keep labels deterministic; copy otherwise follows the Mac's language.
		app.launchArguments += ["-ApplePersistenceIgnoreState", "YES", "-appLanguage", "en", "-uiTesting"]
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

	// Dockless (LSUIElement) app: no main menu bar, so drive Settings/About
	// through the MenuBarExtra status item and the popover header buttons.
	@MainActor
	private func openPopover() {
		launchAndActivate()
		let statusItem = app.statusItems.firstMatch
		XCTAssertTrue(statusItem.waitForExistence(timeout: 20), "Menu-bar status item never appeared")
		statusItem.click()
		// First status-bar click in a fresh runner sometimes misses while the
		// menu bar settles — retry once before failing.
		if !app.buttons["Open Settings"].waitForExistence(timeout: 15) {
			statusItem.click()
		}
		// The popover header buttons prove the popover opened.
		XCTAssertTrue(app.buttons["Open Settings"].waitForExistence(timeout: 15), "Menu-bar popover never appeared")
	}

	@MainActor
	private func openSettings() throws -> XCUIElement {
		openPopover()
		app.buttons["Open Settings"].click()
		// Scope by the pane tabs instead of the title: only the Settings
		// window hosts them, and the title is not a stable handle.
		let deadline = Date().addingTimeInterval(20)
		while Date() < deadline {
			for index in 0..<app.windows.count {
				let window = app.windows.element(boundBy: index)
				if settingsTab(named: "General", in: window) != nil {
					return window
				}
			}
			RunLoop.main.run(until: Date().addingTimeInterval(0.2))
		}
		XCTFail("Settings window never appeared")
		return app.windows.firstMatch
	}

	/// Settings is a tabbed window; the tabs live in the window toolbar but
	/// expose as buttons in some macOS versions and radio buttons in others.
	@MainActor
	private func settingsTab(named title: String, in window: XCUIElement) -> XCUIElement? {
		let queries = [window.toolbars.buttons, window.buttons, window.radioButtons]
		for query in queries {
			let tab = query[title]
			if tab.exists {
				return tab
			}
		}
		return nil
	}

	@MainActor
	private func selectSettingsTab(_ title: String, in window: XCUIElement) {
		guard let tab = settingsTab(named: title, in: window) else {
			XCTFail("Missing Settings tab: \(title)")
			return
		}
		XCTAssertTrue(tab.waitForExistence(timeout: 10))
		tab.click()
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
	func testSettingsTabsListAllPanes() throws {
		let settings = try openSettings()
		for pane in ["General", "Appearance", "Usage", "Updates", "About"] {
			XCTAssertNotNil(
				settingsTab(named: pane, in: settings),
				"Missing Settings tab: \(pane)"
			)
		}
	}

	@MainActor
	func testGeneralPaneContent() throws {
		let settings = try openSettings()
		selectSettingsTab("General", in: settings)
		XCTAssertTrue(settings.staticTexts["Start at login"].waitForExistence(timeout: 10))
		XCTAssertTrue(settings.staticTexts["Enable notifications"].waitForExistence(timeout: 10))
	}

	@MainActor
	func testAppearancePaneContent() throws {
		let settings = try openSettings()
		selectSettingsTab("Appearance", in: settings)
		XCTAssertTrue(settings.staticTexts["Menu Bar"].waitForExistence(timeout: 10))
		XCTAssertTrue(settings.staticTexts["Status Symbols"].waitForExistence(timeout: 10))
		XCTAssertTrue(settings.staticTexts["Menu Layout"].waitForExistence(timeout: 10))
		XCTAssertTrue(settings.staticTexts["Graph"].waitForExistence(timeout: 10))
	}

	@MainActor
	func testUsagePaneContent() throws {
		let settings = try openSettings()
		selectSettingsTab("Usage", in: settings)
		XCTAssertTrue(settings.staticTexts["Period"].waitForExistence(timeout: 10))
		XCTAssertTrue(settings.staticTexts["MOST ACTIVE DAY"].waitForExistence(timeout: 10))
		XCTAssertTrue(settings.staticTexts["YOUR DATA USAGE"].waitForExistence(timeout: 10))
		XCTAssertTrue(settings.staticTexts["Track usage history"].waitForExistence(timeout: 10))
		XCTAssertTrue(settings.staticTexts["Sample every"].waitForExistence(timeout: 10))
	}

	@MainActor
	func testUpdatesPaneContent() throws {
		let settings = try openSettings()
		selectSettingsTab("Updates", in: settings)

		XCTAssertTrue(settings.staticTexts["Automatic Updates"].waitForExistence(timeout: 10))
		XCTAssertTrue(
			settings.staticTexts["Automatically download and install updates"]
				.waitForExistence(timeout: 10)
		)
		XCTAssertTrue(settings.staticTexts["Current version"].waitForExistence(timeout: 10))
		XCTAssertTrue(settings.staticTexts["Not checked yet"].waitForExistence(timeout: 10))
		XCTAssertFalse(settings.staticTexts["Automatically install updates"].exists)

		let checkNow = settings.buttons["Check now"]
		XCTAssertTrue(checkNow.waitForExistence(timeout: 10))
		checkNow.click()

		XCTAssertTrue(settings.staticTexts["Up-to-date"].waitForExistence(timeout: 10))
	}

	// MARK: - About window

	@MainActor
	func testAboutOpensViaPopover() throws {
		openPopover()
		app.buttons["Open About"].click()

		let about = app.windows["About Ethernet Monitor"]
		XCTAssertTrue(about.waitForExistence(timeout: 20))
		XCTAssertTrue(about.staticTexts["Ethernet Monitor"].waitForExistence(timeout: 10))
	}

	// MARK: - App menu while popover open

	@MainActor
	func testAppMenuShowsAboutAndQuitWhilePopoverOpen() throws {
		openPopover()
		// Opening the popover escalates to regular and activates, so the
		// menu bar carries our name with the standard app-menu items.
		let appMenu = app.menuBars.menuBarItems["Ethernet Monitor"]
		XCTAssertTrue(appMenu.waitForExistence(timeout: 20), "App menu never appeared while popover open")
		XCTAssertTrue(appMenu.menus.menuItems["About Ethernet Monitor"].waitForExistence(timeout: 10))
		XCTAssertTrue(appMenu.menus.menuItems["Quit Ethernet Monitor"].waitForExistence(timeout: 10))
	}

	@MainActor
	func testAboutOpensViaAppMenuDropdown() throws {
		openPopover()
		let aboutItem = openAppMenuDropdown()
		aboutItem.click()

		let about = app.windows["About Ethernet Monitor"]
		XCTAssertTrue(about.waitForExistence(timeout: 20))
		XCTAssertTrue(about.staticTexts["Ethernet Monitor"].waitForExistence(timeout: 10))
	}

	/// Opens the app menu after the popover has escalated the app to regular.
	///
	/// Two quirks make a naive press unreliable: while the popover is open the
	/// menu bar item exposes no usable frame, and an app that is not frontmost
	/// shows the runner's menu bar instead of ours. Close the popover first,
	/// make sure we are frontmost, then click inside `DockIconPolicy`'s revert
	/// grace — which is why the app re-opens the popover between attempts.
	@MainActor
	private func openAppMenuDropdown(maxAttempts: Int = 3) -> XCUIElement {
		let appMenu = app.menuBars.menuBarItems["Ethernet Monitor"]
		let aboutItem = appMenu.menus.menuItems["About Ethernet Monitor"]
		for _ in 0..<maxAttempts {
			closePopover()
			waitForForeground()
			guard appMenu.waitForExistence(timeout: 2) else {
				openPopoverFromStatusItem()
				continue
			}
			if appMenu.isHittable {
				appMenu.click()
			} else {
				appMenu.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.5))
					.press(forDuration: 0.2)
			}
			if waitForHittable(aboutItem, timeout: 2) {
				return aboutItem
			}
			openPopoverFromStatusItem()
		}
		XCTFail(
			"App menu dropdown never opened"
				+ " (state: \(app.state.rawValue)"
				+ ", bar item exists: \(appMenu.exists)"
				+ ", hittable: \(appMenu.isHittable)"
				+ ", about item exists: \(aboutItem.exists))"
		)
		return aboutItem
	}

	/// Closes the popover through the status item, the same click users make.
	@MainActor
	private func closePopover() {
		guard app.buttons["Open Settings"].exists else {
			return
		}
		app.statusItems.firstMatch.click()
		_ = app.buttons["Open Settings"].waitForNonExistence(timeout: 5)
	}

	@MainActor
	private func waitForForeground() {
		app.activate()
		let deadline = Date().addingTimeInterval(5)
		while app.state != .runningForeground && Date() < deadline {
			RunLoop.main.run(until: Date().addingTimeInterval(0.1))
		}
	}

	/// Brings the popover back after a failed menu attempt, re-escalating the
	/// app so the menu bar carries our name again.
	@MainActor
	private func openPopoverFromStatusItem() {
		if app.buttons["Open Settings"].waitForExistence(timeout: 1) {
			return
		}
		let statusItem = app.statusItems.firstMatch
		XCTAssertTrue(statusItem.waitForExistence(timeout: 20), "Menu-bar status item never appeared")
		statusItem.click()
		if !app.buttons["Open Settings"].waitForExistence(timeout: 15) {
			statusItem.click()
		}
		XCTAssertTrue(app.buttons["Open Settings"].waitForExistence(timeout: 15), "Menu-bar popover never reopened")
	}

	/// Non-failing wait, used only to decide whether a retry is needed.
	@MainActor
	private func waitForHittable(_ element: XCUIElement, timeout: TimeInterval) -> Bool {
		let deadline = Date().addingTimeInterval(timeout)
		while Date() < deadline {
			if element.exists && element.isHittable {
				return true
			}
			RunLoop.main.run(until: Date().addingTimeInterval(0.05))
		}
		return element.exists && element.isHittable
	}
}
