//
//  ByteCounterProviderTests.swift
//  Ethernet MonitorTests
//
//  The sysctl counter reader: unknown interfaces fail instead of reading zero.
//

import Testing
@testable import Ethernet_Monitor

@Suite("SystemInterfaceByteCountProvider")
struct SystemInterfaceByteCountProviderTests {
	@Test func unknownInterfaceYieldsNoReading() {
		let provider = SystemInterfaceByteCountProvider()
		#expect(provider.counts(for: "nosuchif0") == nil)
	}
}
