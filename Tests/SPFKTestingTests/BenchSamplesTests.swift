// Copyright Ryan Francesconi. All Rights Reserved. Revision History at https://github.com/ryanfrancesconi/spfk-testing

import Foundation
@testable import SPFKBench
import Testing

@Suite struct BenchSamplesTests {
    @Test func medianIsTheMiddleValueRegardlessOfOrder() {
        let samples = BenchSamples([9, 1, 5, 3, 7])
        #expect(samples.median == 5)
        #expect(samples.min == 1)
        #expect(samples.max == 9)
        #expect(samples.values == [9, 1, 5, 3, 7])
    }

    @Test func evenCountTakesTheUpperMedian() {
        #expect(BenchSamples([4, 1, 3, 2]).median == 3)
    }

    @Test func spreadIsTheRangeOverTheMedian() {
        #expect(BenchSamples([90, 100, 110]).spreadPercent == 20)
        #expect(BenchSamples([0, 0]).spreadPercent == 0)
    }

    /// A fake clock that each call to `body` advances by the next duration, in milliseconds.
    private final class FakeClock {
        var now: UInt64 = 0
        var durations: [UInt64]

        init(durations: [UInt64]) { self.durations = durations }

        func advance() { now += durations.removeFirst() * 1_000_000 }
    }

    @Test func warmupIterationsAreDiscarded() async {
        let clock = FakeClock(durations: [500, 10, 12, 11])
        var prepared = 0

        let samples = await sample(
            iterations: 3, warmup: 1, clock: { clock.now }, usage: { nil },
            prepare: { prepared += 1 },
            { _ in clock.advance() }
        )

        #expect(samples.values == [10, 12, 11])
        #expect(prepared == 4)
        #expect(samples.usage == nil)
    }

    @Test func eachCounterIsItsOwnMedianOverTheTimedIterations() async {
        // Cumulative, as the kernel reports them: the body advances the total by the next cost.
        var total = ResourceUsage(cpuMs: 100, instructions: 1000, cycles: 1000, performanceCycles: 1000)
        var costs = [
            ResourceUsage(cpuMs: 900, instructions: 9000, cycles: 9000, performanceCycles: 0),
            ResourceUsage(cpuMs: 1, instructions: 30, cycles: 100, performanceCycles: 50),
            ResourceUsage(cpuMs: 3, instructions: 10, cycles: 300, performanceCycles: 300),
            ResourceUsage(cpuMs: 2, instructions: 20, cycles: 200, performanceCycles: 20),
        ]

        let samples = await sample(
            iterations: 3, warmup: 1, clock: { 0 }, usage: { total }, prepare: {},
            { _ in
                let cost = costs.removeFirst()
                total.cpuMs += cost.cpuMs
                total.instructions += cost.instructions
                total.cycles += cost.cycles
                total.performanceCycles += cost.performanceCycles
            }
        )
        let measured = RegressionCase(id: "a", status: .ok, samples: samples, note: nil)

        #expect(measured.cpuMs == 2)
        #expect(measured.instructions == 20)
        #expect(measured.instructionsMin == 10)
        #expect(measured.instructionsMax == 30)
        #expect(measured.cycles == 200)
        #expect(measured.pCoreShare == 0.5)
    }

    /// Zeros would read as a case that stopped doing any work.
    @Test func countersThatFailOnceAreAbsentRatherThanZero() async {
        let usage = ResourceUsage(cpuMs: 1, instructions: 1, cycles: 1, performanceCycles: 1)
        var reads = 0

        let samples = await sample(
            iterations: 3, warmup: 0, clock: { 0 },
            usage: {
                reads += 1
                return reads == 4 ? nil : usage
            },
            prepare: {}, { _ in }
        )
        let measured = RegressionCase(id: "a", status: .ok, samples: samples, note: nil)

        #expect(samples.values.count == 3)
        #expect(measured.instructions == nil)
        #expect(measured.cpuMs == nil)
        #expect(measured.pCoreShare == nil)
    }

    #if os(macOS)
        /// Guards the tick conversion and the struct version: a thread kept busy for 50 ms of its own
        /// CPU time is at least 50 ms of the process's.
        @Test func theKernelCountsABusyThread() throws {
            let before = try #require(ResourceUsage.current())
            let start = clock_gettime_nsec_np(CLOCK_THREAD_CPUTIME_ID)
            while clock_gettime_nsec_np(CLOCK_THREAD_CPUTIME_ID) - start < 50_000_000 {}
            let spent = try #require(ResourceUsage.current()) - before

            #expect(spent.cpuMs >= 49)
            #expect(spent.cpuMs < 50000)
            #expect(spent.instructions > 0)
            let share = try #require(spent.performanceCoreShare)
            #expect((0 ... 1).contains(share))
        }
    #endif

    @Test func aFailedCaseIsRecordedAndTheRunContinues() async throws {
        struct Failure: Error {}
        var run = RegressionRun(bench: "test")

        await run.measure("a.fails", iterations: 1, warmup: 0) { throw Failure() }
        await run.measure("b.counts", iterations: 2, warmup: 0) { 42 }
        run.skip("c.absent", note: "no corpus")

        #expect(run.cases.map(\.status) == [.failed, .ok, .skipped])
        #expect(run.cases[1].count == 42)
        #expect(run.cases[1].n == 2)

        let json = try #require(String(data: try run.jsonData(), encoding: .utf8))
        #expect(json.contains("\"median_ms\""))
    }
}
