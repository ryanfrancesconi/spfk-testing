// Copyright Ryan Francesconi. All Rights Reserved. Revision History at https://github.com/ryanfrancesconi/spfk-testing

import Foundation

/// What the whole process has spent on the CPU, every thread included, as the kernel counts it.
///
/// Two snapshots subtract to the cost of the work between them. The same work retires the same
/// instructions on a slow machine as on a fast one, which wall time alone cannot say.
public struct ResourceUsage: Sendable, Equatable {
    public var cpuMs: Double
    public var instructions: UInt64
    public var cycles: UInt64

    /// The part of `cycles` spent on performance cores.
    public var performanceCycles: UInt64

    public init(cpuMs: Double, instructions: UInt64, cycles: UInt64, performanceCycles: UInt64) {
        self.cpuMs = cpuMs
        self.instructions = instructions
        self.cycles = cycles
        self.performanceCycles = performanceCycles
    }

    /// From 0 to 1, or `nil` when no cycles were counted.
    public var performanceCoreShare: Double? {
        cycles > 0 ? Double(performanceCycles) / Double(cycles) : nil
    }

    /// `nil` when the kernel refuses the call, and always off macOS, where it is not public.
    public static func current() -> ResourceUsage? {
        #if os(macOS)
            var info = rusage_info_v6()

            let result = withUnsafeMutablePointer(to: &info) {
                $0.withMemoryRebound(to: rusage_info_t?.self, capacity: 1) {
                    proc_pid_rusage(getpid(), RUSAGE_INFO_V6, $0)
                }
            }

            guard result == 0 else { return nil }

            return ResourceUsage(
                cpuMs: Double(info.ri_user_time + info.ri_system_time) * millisecondsPerTick,
                instructions: info.ri_instructions,
                cycles: info.ri_cycles,
                performanceCycles: info.ri_pcycles
            )
        #else
            return nil
        #endif
    }

    /// `later - earlier`, for two snapshots of one process.
    public static func - (later: ResourceUsage, earlier: ResourceUsage) -> ResourceUsage {
        ResourceUsage(
            cpuMs: later.cpuMs - earlier.cpuMs,
            instructions: later.instructions - earlier.instructions,
            cycles: later.cycles - earlier.cycles,
            performanceCycles: later.performanceCycles - earlier.performanceCycles
        )
    }

    #if os(macOS)
        /// The kernel reports CPU time in mach ticks, not nanoseconds.
        private static let millisecondsPerTick: Double = {
            var timebase = mach_timebase_info()
            mach_timebase_info(&timebase)
            return Double(timebase.numer) / Double(timebase.denom) / 1_000_000
        }()
    #endif
}
