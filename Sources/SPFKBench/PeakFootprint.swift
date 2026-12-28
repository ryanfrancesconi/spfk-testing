// Copyright Ryan Francesconi. All Rights Reserved. Revision History at https://github.com/ryanfrancesconi/spfk-testing

import Foundation
import os

/// This process's physical footprint right now, in MB, as Activity Monitor's Memory column reports it.
public func footprintMB() -> Double {
    var info = task_vm_info_data_t()
    var count = mach_msg_type_number_t(MemoryLayout<task_vm_info_data_t>.size / MemoryLayout<natural_t>.size)

    let result = withUnsafeMutablePointer(to: &info) {
        $0.withMemoryRebound(to: integer_t.self, capacity: Int(count)) {
            task_info(mach_task_self_, task_flavor_t(TASK_VM_INFO), $0, &count)
        }
    }

    guard result == KERN_SUCCESS else { return 0 }
    return Double(info.phys_footprint) / 1_048_576
}

/// The bytes allocated and not yet freed across every malloc zone, in MB.
///
/// Leaves out pages the allocator keeps after a free, which ``footprintMB()`` counts, and memory that
/// is not malloc's, such as an IOSurface.
public func liveHeapMB() -> Double {
    var statistics = malloc_statistics_t()
    malloc_zone_statistics(nil, &statistics)
    return Double(statistics.size_in_use) / 1_048_576
}

/// The highest footprint seen between ``start()`` and ``stop()``, sampled on its own thread.
///
/// A thread rather than a task, so work saturating the cooperative pool cannot starve the samples.
public final class PeakFootprint: Sendable {
    private struct State: Sendable {
        var peak: Double = 0
        var running = false
    }

    private let interval: TimeInterval
    private let state = OSAllocatedUnfairLock(initialState: State())

    public init(interval: TimeInterval = 0.05) {
        self.interval = interval
    }

    public func start() {
        state.withLock { $0 = State(peak: footprintMB(), running: true) }

        Thread.detachNewThread { [self] in
            while state.withLock({ $0.running }) {
                let current = footprintMB()
                state.withLock { $0.peak = max($0.peak, current) }
                Thread.sleep(forTimeInterval: interval)
            }
        }
    }

    /// Stops sampling and returns the peak in MB.
    @discardableResult
    public func stop() -> Double {
        let current = footprintMB()

        return state.withLock { state in
            state.running = false
            state.peak = max(state.peak, current)
            return state.peak
        }
    }
}
