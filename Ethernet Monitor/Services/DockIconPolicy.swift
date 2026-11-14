//
//  DockIconPolicy.swift
//  Ethernet Monitor
//
//  Dock icon and app menu while the popover, app menu, or aux windows are open.
//

import AppKit

/// Brings the app forward; injectable so the state machine is testable.
protocol AppFronting {
	@discardableResult func setPolicy(_ policy: NSApplication.ActivationPolicy) -> Bool
	func activate()
}

/// Production fronting: escalates the agent app to regular (Dock icon, Cmd-Tab)
/// and activates it so the menu bar shows our name with About and Quit.
/// Reverts to accessory on close. Runs on the main thread; callers are
/// MainActor-isolated.
struct SystemAppFronter: AppFronting {
	func setPolicy(_ policy: NSApplication.ActivationPolicy) -> Bool {
		NSApp.setActivationPolicy(policy)
	}

	func activate() {
		NSApp.activate()
	}
}

/// Runs an action after a delay; injectable so the revert grace is testable
/// without wall-clock waits.
protocol RevertScheduler {
	func schedule(after delay: TimeInterval, action: @escaping () -> Void) -> AnyObject
	func cancel(_ token: AnyObject)
}

/// Production scheduler: main-queue delayed work, cancelable.
struct MainQueueScheduler: RevertScheduler {
	func schedule(after delay: TimeInterval, action: @escaping () -> Void) -> AnyObject {
		let item = DispatchWorkItem(block: action)
		DispatchQueue.main.asyncAfter(deadline: .now() + delay, execute: item)
		return item
	}

	func cancel(_ token: AnyObject) {
		(token as? DispatchWorkItem)?.cancel()
	}
}

/// Shows the Dock icon and app menu while the menu-bar popover is open, hides
/// them once the popover, the app menu, and aux windows are all closed.
/// The revert waits a short grace: clicking the app name closes the popover
/// on the same click that opens the menu, and reverting in between freezes
/// the menu mid-track. A menu opening inside the grace cancels the revert.
/// Duplicate opens and stray closes are no-ops, so rapid toggling never
/// leaves the policy stuck.
@MainActor
final class DockIconPolicy {
	/// Grace before reverting; menu tracking always arrives inside it. Two
	/// seconds leaves room for an accessibility-driven click, which is slower
	/// than a human one.
	static let revertGrace: TimeInterval = 2.0

	private let fronter: AppFronting
	private let scheduler: RevertScheduler
	private var isPopoverOpen = false
	private var isMenuOpen = false
	private var auxWindowCount = 0
	private var appliedPolicy: NSApplication.ActivationPolicy = .accessory
	private var pendingRevert: AnyObject?
	private var observers: [NSObjectProtocol] = []

	init(fronter: AppFronting, scheduler: RevertScheduler) {
		self.fronter = fronter
		self.scheduler = scheduler
		installObservers()
	}

	deinit {
		for observer in observers {
			NotificationCenter.default.removeObserver(observer)
		}
	}

	/// App-lifetime observers: the popover's views are not mounted while a
	/// window is closing, so notifications can't be relayed from there.
	private func installObservers() {
		let center = NotificationCenter.default
		observers.append(
			center.addObserver(
				forName: NSMenu.didBeginTrackingNotification,
				object: nil,
				queue: .main
			) { [weak self] note in
				MainActor.assumeIsolated {
					guard DockIconPolicy.isAppMenu(note.object as? NSMenu, root: NSApp.mainMenu) else {
						return
					}
					self?.appMenuDidOpen()
				}
			}
		)
		observers.append(
			center.addObserver(
				forName: NSMenu.didEndTrackingNotification,
				object: nil,
				queue: .main
			) { [weak self] note in
				MainActor.assumeIsolated {
					guard DockIconPolicy.isAppMenu(note.object as? NSMenu, root: NSApp.mainMenu) else {
						return
					}
					self?.appMenuDidClose()
				}
			}
		)
		observers.append(
			center.addObserver(
				forName: .auxWindowDidOpen,
				object: nil,
				queue: .main
			) { [weak self] _ in
				MainActor.assumeIsolated {
					self?.auxWindowDidOpen()
				}
			}
		)
		observers.append(
			center.addObserver(
				forName: .auxWindowDidClose,
				object: nil,
				queue: .main
			) { [weak self] _ in
				MainActor.assumeIsolated {
					self?.auxWindowDidClose()
				}
			}
		)
	}

	/// True when the menu belongs to the main menu hierarchy (walk the
	/// supermenu chain; our app menu is flat, so nesting beyond one level
	/// is not tracked). Pass NSApp.mainMenu as root in production.
	static func isAppMenu(_ menu: NSMenu?, root: NSMenu?) -> Bool {
		var current = menu
		while let candidate = current {
			if candidate === root {
				return true
			}
			current = candidate.supermenu
		}
		return false
	}

	func popoverDidOpen() {
		guard !isPopoverOpen else {
			return
		}
		isPopoverOpen = true
		cancelPendingRevert()
		// Escalate first: activating an accessory app doesn't bring its
		// menu bar forward, so the app menu would exist but stay unusable.
		syncPolicy()
		fronter.activate()
	}

	func popoverDidClose() {
		guard isPopoverOpen else {
			return
		}
		isPopoverOpen = false
		scheduleRevert()
	}

	func appMenuDidOpen() {
		guard !isMenuOpen else {
			return
		}
		isMenuOpen = true
		cancelPendingRevert()
		syncPolicy()
	}

	func appMenuDidClose() {
		guard isMenuOpen else {
			return
		}
		isMenuOpen = false
		cancelPendingRevert()
		syncPolicy()
	}

	/// Settings or About opened; holds the Dock icon while aux UI is up.
	func auxWindowDidOpen() {
		auxWindowCount += 1
		cancelPendingRevert()
		syncPolicy()
	}

	/// One aux window closed; reverts only when the last one closes.
	func auxWindowDidClose() {
		guard auxWindowCount > 0 else {
			return
		}
		auxWindowCount -= 1
		if auxWindowCount == 0 {
			scheduleRevert()
		}
	}

	private func scheduleRevert() {
		cancelPendingRevert()
		pendingRevert = scheduler.schedule(after: Self.revertGrace) { [weak self] in
			guard let self else {
				return
			}
			MainActor.assumeIsolated {
				self.syncPolicy()
			}
		}
	}

	private func cancelPendingRevert() {
		if let pendingRevert {
			scheduler.cancel(pendingRevert)
			self.pendingRevert = nil
		}
	}

	private func syncPolicy() {
		let desired: NSApplication.ActivationPolicy = (isPopoverOpen || isMenuOpen || auxWindowCount > 0) ? .regular : .accessory
		guard desired != appliedPolicy else {
			return
		}
		appliedPolicy = desired
		fronter.setPolicy(desired)
	}
}

/// Aux-window open/close signals; the App scene owns the policy while
/// Settings and About views only post these notifications.
extension Notification.Name {
	static let auxWindowDidOpen = Notification.Name("AuxWindowDidOpen")
	static let auxWindowDidClose = Notification.Name("AuxWindowDidClose")
}
