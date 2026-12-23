// Copyright Ryan Francesconi. All Rights Reserved. Revision History at https://github.com/ryanfrancesconi/spfk-testing

import Foundation

/// Wall-clock durations of one measured operation, in milliseconds, warm-up excluded.
public struct BenchSamples: Sendable, Equatable {
    /// In the order they were taken. Never empty.
    public let values: [Double]

    /// What each of `values` cost, in the same order, or `nil` when any of them could not be read.
    public let usage: [ResourceUsage]?

    private let sorted: [Double]

    public init(_ values: [Double], usage: [ResourceUsage]? = nil) {
        precondition(!values.isEmpty, "BenchSamples needs at least one sample")
        precondition(usage == nil || usage?.count == values.count, "One usage per sample")
        self.values = values
        self.usage = usage
        sorted = values.sorted()
    }

    /// The upper median for an even count, so a single sample is its own median.
    public var median: Double { sorted[sorted.count / 2] }

    public var min: Double { sorted[0] }

    public var max: Double { sorted[sorted.count - 1] }

    /// The range as a percentage of the median.
    public var spreadPercent: Double {
        median > 0 ? (max - min) / median * 100 : 0
    }

    /// The upper median of one counter over the iterations, taken apart from the other counters.
    func medianUsage<Value: Comparable>(_ counter: (ResourceUsage) -> Value?) -> Value? {
        guard let counted = usage?.compactMap(counter).sorted(), !counted.isEmpty else { return nil }
        return counted[counted.count / 2]
    }
}

// MARK: - Sampling

/// Runs `body` `warmup + iterations` times and keeps the last `iterations` durations.
///
/// `prepare` runs before every iteration, warm-up included, and is not timed.
public func sample<T>(
    iterations: Int,
    warmup: Int = 0,
    prepare: () async throws -> T,
    _ body: (T) async throws -> Void
) async rethrows -> BenchSamples {
    try await sample(
        iterations: iterations, warmup: warmup, clock: { DispatchTime.now().uptimeNanoseconds },
        usage: ResourceUsage.current, prepare: prepare, body
    )
}

func sample<T>(
    iterations: Int,
    warmup: Int,
    clock: () -> UInt64,
    usage: () -> ResourceUsage?,
    prepare: () async throws -> T,
    _ body: (T) async throws -> Void
) async rethrows -> BenchSamples {
    precondition(iterations > 0 && warmup >= 0)

    var values: [Double] = []
    values.reserveCapacity(iterations)
    var usages: [ResourceUsage] = []
    usages.reserveCapacity(iterations)

    for index in 0 ..< warmup + iterations {
        let input = try await prepare()
        // Read outside the clock, so its own cost is never in the wall time.
        let usageBefore = usage()
        let start = clock()
        try await body(input)
        let elapsed = clock() - start
        let usageAfter = usage()

        if index >= warmup {
            values.append(Double(elapsed) / 1_000_000)

            if let usageBefore, let usageAfter {
                usages.append(usageAfter - usageBefore)
            }
        }
    }

    return BenchSamples(values, usage: usages.count == values.count ? usages : nil)
}
