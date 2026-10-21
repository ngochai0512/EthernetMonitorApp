//
//  DockIconPolicyTests.swift
//  Ethernet MonitorTests
//
//  Popover open/close drives the Dock icon and activation, idempotently,
//  with a grace so the app menu never freezes mid-track.
//

import AppKit
import Testing
@testable import Ethernet_Monitor

@Suite("DockIconPolicy")
struct DockIconPolicyTests {
	final class MockAppFronter: AppFronting, @unchecked Sendable {
		enum Event: Equatable {
			case policy(NSApplication.ActivationPolicy)
			case activate
		}

		private let lock = NSLock()
		private(set) var policies: [NSApplication.ActivationPolicy] = []
		private(set) var events: [Event] = []
		private(set) var activateCount = 0

		@discardableResult
		func setPolicy(_ policy: NSApplication.ActivationPolicy) -> Bool {
			lock.lock()
			defer { lock.unlock() }
			policies.append(policy)
			events.append(.policy(policy))
			return true
		}

		func activate() {
			lock.lock()
			defer { lock.unlock() }
			activateCount += 1
			events.append(.activate)
		}
	}

	/// Manual scheduler: production waits out the grace on the main queue.
	final class MockScheduler: RevertScheduler, @unchecked Sendable {
		private final class Token {
		}

		private let lock = NSLock()
		private(set) var scheduledCount = 0
		private(set) var cancelledCount = 0
		private var pending: [(token: Token, action: () -> Void)] = []

		func schedule(after delay: TimeInterval, action: @escaping () -> Void) -> AnyObject {
			lock.lock()
			defer { lock.unlock() }
			scheduledCount += 1
			let token = Token()
			pending.append((token, action))
			return token
		}

		func cancel(_ token: AnyObject) {
			lock.lock()
			defer { lock.unlock() }
			guard let token = token as? Token else {
				return
			}
			if pending.contains(where: { $0.token === token }) {
				cancelledCount += 1
			}
			pending.removeAll(where: { $0.token === token })
		}

		func firePending() {
			let actions: [() -> Void] = lock.withLock {
				defer { pending.removeAll() }
				return pending.map(\.action)
			}
			actions.forEach { $0() }
		}

		var pendingCount: Int {
			lock.withLock { pending.count }
		}
	}

	@MainActor
	private func makePolicy() -> (DockIconPolicy, MockAppFronter, MockScheduler) {
		let fronter = MockAppFronter()
		let scheduler = MockScheduler()
		return (DockIconPolicy(fronter: fronter, scheduler: scheduler), fronter, scheduler)
	}

	@Test @MainActor func openShowsDockIcon() {
		let (policy, fronter, _) = makePolicy()
		policy.popoverDidOpen()
		#expect(fronter.policies == [.regular])
	}

	@Test @MainActor func openActivatesApp() {
		let (policy, fronter, _) = makePolicy()
		policy.popoverDidOpen()
		#expect(fronter.activateCount == 1)
	}

	@Test @MainActor func openEscalatesBeforeActivating() {
		let (policy, fronter, _) = makePolicy()
		policy.popoverDidOpen()
		// Activating an accessory app does not bring its menu bar forward.
		#expect(fronter.events == [.policy(.regular), .activate])
	}

	@Test @MainActor func closeRevertsAfterGrace() {
		let (policy, fronter, scheduler) = makePolicy()
		policy.popoverDidOpen()
		policy.popoverDidClose()
		#expect(fronter.policies == [.regular])
		#expect(scheduler.pendingCount == 1)
		scheduler.firePending()
		#expect(fronter.policies == [.regular, .accessory])
	}

	@Test @MainActor func closeDoesNotActivate() {
		let (policy, fronter, scheduler) = makePolicy()
		policy.popoverDidOpen()
		policy.popoverDidClose()
		scheduler.firePending()
		#expect(fronter.activateCount == 1)
	}

	@Test @MainActor func duplicateOpenSetsOnce() {
		let (policy, fronter, _) = makePolicy()
		policy.popoverDidOpen()
		policy.popoverDidOpen()
		#expect(fronter.policies == [.regular])
		#expect(fronter.activateCount == 1)
	}

	@Test @MainActor func strayCloseSchedulesNothing() {
		let (policy, fronter, scheduler) = makePolicy()
		policy.popoverDidClose()
		#expect(fronter.policies.isEmpty)
		#expect(fronter.activateCount == 0)
		#expect(scheduler.scheduledCount == 0)
	}

	@Test @MainActor func reopenAfterCloseSetsAgain() {
		let (policy, fronter, scheduler) = makePolicy()
		policy.popoverDidOpen()
		policy.popoverDidClose()
		scheduler.firePending()
		policy.popoverDidOpen()
		#expect(fronter.policies == [.regular, .accessory, .regular])
		#expect(fronter.activateCount == 2)
	}

	@Test @MainActor func reopenCancelsPendingRevert() {
		let (policy, fronter, scheduler) = makePolicy()
		policy.popoverDidOpen()
		policy.popoverDidClose()
		policy.popoverDidOpen()
		#expect(scheduler.cancelledCount == 1)
		scheduler.firePending()
		#expect(fronter.policies == [.regular])
	}

	@Test @MainActor func menuOpenAfterCloseCancelsRevert() {
		let (policy, fronter, scheduler) = makePolicy()
		policy.popoverDidOpen()
		policy.popoverDidClose()
		policy.appMenuDidOpen()
		#expect(scheduler.cancelledCount == 1)
		scheduler.firePending()
		#expect(fronter.policies == [.regular])
		policy.appMenuDidClose()
		#expect(fronter.policies == [.regular, .accessory])
	}

	@Test @MainActor func closeWhileMenuOpenStaysRegular() {
		let (policy, fronter, scheduler) = makePolicy()
		policy.popoverDidOpen()
		policy.appMenuDidOpen()
		policy.popoverDidClose()
		scheduler.firePending()
		#expect(fronter.policies == [.regular])
		policy.appMenuDidClose()
		#expect(fronter.policies == [.regular, .accessory])
	}

	@Test @MainActor func menuOpenAloneEscalatesWithoutActivate() {
		let (policy, fronter, _) = makePolicy()
		policy.appMenuDidOpen()
		#expect(fronter.policies == [.regular])
		#expect(fronter.activateCount == 0)
		policy.appMenuDidClose()
		#expect(fronter.policies == [.regular, .accessory])
	}

	@Test @MainActor func strayMenuCloseSetsNothing() {
		let (policy, fronter, _) = makePolicy()
		policy.appMenuDidClose()
		#expect(fronter.policies.isEmpty)
		#expect(fronter.activateCount == 0)
	}

	@Test @MainActor func duplicateMenuOpenSetsOnce() {
		let (policy, fronter, _) = makePolicy()
		policy.appMenuDidOpen()
		policy.appMenuDidOpen()
		#expect(fronter.policies == [.regular])
	}

	@Test @MainActor func auxOpenAloneEscalatesWithoutActivate() {
		let (policy, fronter, _) = makePolicy()
		policy.auxWindowDidOpen()
		#expect(fronter.policies == [.regular])
		#expect(fronter.activateCount == 0)
		policy.auxWindowDidClose()
	}

	@Test @MainActor func popoverCloseWhileAuxOpenStaysRegular() {
		let (policy, fronter, scheduler) = makePolicy()
		policy.popoverDidOpen()
		policy.auxWindowDidOpen()
		policy.popoverDidClose()
		scheduler.firePending()
		#expect(fronter.policies == [.regular])
		policy.auxWindowDidClose()
		scheduler.firePending()
		#expect(fronter.policies == [.regular, .accessory])
	}

	@Test @MainActor func auxOpenCancelsPendingRevert() {
		let (policy, fronter, scheduler) = makePolicy()
		policy.popoverDidOpen()
		policy.popoverDidClose()
		policy.auxWindowDidOpen()
		#expect(scheduler.cancelledCount == 1)
		scheduler.firePending()
		#expect(fronter.policies == [.regular])
	}

	@Test @MainActor func secondAuxHoldsUntilLastCloses() {
		let (policy, fronter, scheduler) = makePolicy()
		policy.auxWindowDidOpen()
		policy.auxWindowDidOpen()
		policy.auxWindowDidClose()
		scheduler.firePending()
		#expect(fronter.policies == [.regular])
		policy.auxWindowDidClose()
		scheduler.firePending()
		#expect(fronter.policies == [.regular, .accessory])
	}

	@Test @MainActor func strayAuxCloseSchedulesNothing() {
		let (policy, fronter, scheduler) = makePolicy()
		policy.auxWindowDidClose()
		#expect(fronter.policies.isEmpty)
		#expect(scheduler.scheduledCount == 0)
	}

	@Test @MainActor func isAppMenuMatchesMainMenuHierarchy() {
		let root = NSMenu()
		let submenu = NSMenu()
		root.addItem(withTitle: "Ethernet Monitor", action: nil, keyEquivalent: "").submenu = submenu
		#expect(DockIconPolicy.isAppMenu(root, root: root))
		#expect(DockIconPolicy.isAppMenu(submenu, root: root))
		#expect(!DockIconPolicy.isAppMenu(NSMenu(), root: root))
		#expect(!DockIconPolicy.isAppMenu(nil, root: root))
		#expect(!DockIconPolicy.isAppMenu(submenu, root: nil))
	}
}
