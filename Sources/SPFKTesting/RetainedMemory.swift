// Copyright Ryan Francesconi. All Rights Reserved. Revision History at https://github.com/ryanfrancesconi/spfk-testing

import Foundation
import SPFKBench

/// What ``retainedMemoryMB(warmUp:measured:width:reading:_:)`` reads.
public enum RetainedMemoryReading: Sendable {
    /// Everything the process holds, freed pages the allocator has kept included.
    case footprint
    /// Malloc's live bytes. For work that churns many small objects and holds no image or GPU memory.
    case liveHeap

    fileprivate func megabytes() -> Double {
        switch self {
        case .footprint: footprintMB()
        case .liveHeap: liveHeapMB()
        }
    }
}

/// Memory growth in MB over `measured` items run after `warmUp` items, `width` at a time.
///
/// Caches and pools fill on the warm-up; growth after it is what the work keeps per item. The
/// measured items run in two halves and the slower-growing half's rate is scaled to `measured`, so
/// a one-off jump lands in one half and drops out while per-item retention shows in both. Size the
/// input so that what one item could keep is large against that noise: a photo-sized image or a
/// song-length file, not a small fixture, which passes whether it leaks or not.
///
/// ```swift
/// let grown = try await retainedMemoryMB(warmUp: 16, measured: 60, width: 8) { index in
///     try convert(input, to: bin.appendingPathComponent("out-\(index).heic"))
/// }
/// #expect(grown < 100, "grew \(Int(grown)) MB over 60 items")
/// ```
public func retainedMemoryMB(
    warmUp: Int,
    measured: Int,
    width: Int,
    reading: RetainedMemoryReading = .footprint,
    _ item: @escaping @Sendable (Int) async throws -> Void
) async throws -> Double {
    try await runWindowed(0 ..< warmUp, width: width, item)
    let settled = reading.megabytes()

    guard measured >= 2 else {
        try await runWindowed(warmUp ..< warmUp + measured, width: width, item)
        return reading.megabytes() - settled
    }

    let split = warmUp + measured / 2
    try await runWindowed(warmUp ..< split, width: width, item)
    let middle = reading.megabytes()
    try await runWindowed(split ..< warmUp + measured, width: width, item)
    let end = reading.megabytes()

    let firstRate = (middle - settled) / Double(split - warmUp)
    let secondRate = (end - middle) / Double(warmUp + measured - split)
    return min(firstRate, secondRate) * Double(measured)
}

private func runWindowed(
    _ range: Range<Int>,
    width: Int,
    _ item: @escaping @Sendable (Int) async throws -> Void
) async throws {
    try await withThrowingTaskGroup(of: Void.self) { group in
        for index in range {
            if index - range.lowerBound >= max(1, width) { try await group.next() }
            group.addTask { try await item(index) }
        }

        try await group.waitForAll()
    }
}
