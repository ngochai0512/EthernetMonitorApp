//
//  MemoryGuardTests.swift
//  Ethernet MonitorTests
//
//  When the restart prompt fires: thresholds, latch, and the off switch.
//

import Testing
@testable import Ethernet_Monitor

@Suite("MemoryGuard")
@MainActor
struct MemoryGuardTests {
	private final class StubFootprint: MemoryFootprinting, @unchecked Sendable {
		var usageMB: Double
		private(set) var reads = 0

		init(_ usageMB: Double) {
			self.usageMB = usageMB
		}

		func footprintMB() -> Double {
			reads += 1
			return usageMB
		}
	}

	private func makeGuard(
		usageMB: Double,
		thresholdMB: Int
	) -> (MemoryGuard, StubFootprint) {
		let footprint = StubFootprint(usageMB)
		let settings = MockAppSettings(memoryWarningThresholdMB: thresholdMB)
		return (MemoryGuard(footprint: footprint, settings: settings), footprint)
	}

	@Test func staysSilentBelowTheThreshold() {
		let (memoryGuard, _) = makeGuard(usageMB: 149, thresholdMB: 150)
		var warnings: [MemoryGuard.Warning] = []
		memoryGuard.onWarning = { warnings.append($0) }

		memoryGuard.checkNow()

		#expect(warnings.isEmpty)
	}

	@Test func warnsAtTheThresholdWithTheMeasuredUsage() {
		let (memoryGuard, _) = makeGuard(usageMB: 150.4, thresholdMB: 150)
		var warnings: [MemoryGuard.Warning] = []
		memoryGuard.onWarning = { warnings.append($0) }

		memoryGuard.checkNow()

		#expect(warnings.count == 1)
		#expect(warnings.first?.thresholdMB == 150)
		#expect(abs((warnings.first?.usageMB ?? 0) - 150.4) < 0.001)
	}

	@Test func warnsOnlyOncePerLaunch() {
		let (memoryGuard, footprint) = makeGuard(usageMB: 160, thresholdMB: 150)
		var warnings: [MemoryGuard.Warning] = []
		memoryGuard.onWarning = { warnings.append($0) }

		memoryGuard.checkNow()
		footprint.usageMB = 900
		memoryGuard.checkNow()

		#expect(warnings.count == 1)
	}

	@Test func offNeverReadsTheFootprint() {
		let (memoryGuard, footprint) = makeGuard(usageMB: 900, thresholdMB: 0)
		var warnings: [MemoryGuard.Warning] = []
		memoryGuard.onWarning = { warnings.append($0) }

		memoryGuard.checkNow()

		#expect(warnings.isEmpty)
		#expect(footprint.reads == 0)
	}

	@Test func higherThresholdWaitsForItsOwnLimit() {
		let (memoryGuard, footprint) = makeGuard(usageMB: 250, thresholdMB: 300)
		var warnings: [MemoryGuard.Warning] = []
		memoryGuard.onWarning = { warnings.append($0) }

		memoryGuard.checkNow()
		#expect(warnings.isEmpty)

		footprint.usageMB = 310
		memoryGuard.checkNow()
		#expect(warnings.count == 1)
		#expect(warnings.first?.thresholdMB == 300)
	}

	@Test func startChecksImmediately() {
		let (memoryGuard, _) = makeGuard(usageMB: 400, thresholdMB: 150)
		var warnings: [MemoryGuard.Warning] = []
		memoryGuard.onWarning = { warnings.append($0) }

		memoryGuard.start()
		memoryGuard.stop()

		#expect(warnings.count == 1)
	}
}
