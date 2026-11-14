//
//  MemoryFootprint.swift
//  Ethernet Monitor
//
//  Reads the process's physical footprint, the number Activity Monitor shows.
//

import Darwin
import Foundation

protocol MemoryFootprinting: Sendable {
	/// Physical footprint in megabytes, or 0 when the task info call fails.
	func footprintMB() -> Double
}

struct SystemMemoryFootprint: MemoryFootprinting {
	nonisolated func footprintMB() -> Double {
		var info = task_vm_info_data_t()
		var count = mach_msg_type_number_t(
			MemoryLayout<task_vm_info_data_t>.size / MemoryLayout<natural_t>.size
		)
		let status = withUnsafeMutablePointer(to: &info) { pointer in
			pointer.withMemoryRebound(to: integer_t.self, capacity: Int(count)) { rebound in
				task_info(mach_task_self_, task_flavor_t(TASK_VM_INFO), rebound, &count)
			}
		}
		guard status == KERN_SUCCESS else {
			return 0
		}
		return Double(info.phys_footprint) / 1_048_576
	}
}
