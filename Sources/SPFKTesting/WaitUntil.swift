// Copyright Ryan Francesconi. All Rights Reserved. Revision History at https://github.com/ryanfrancesconi/spfk-testing

import Foundation
import Testing

/// Thrown by ``waitUntil(_:timeout:sourceLocation:_:)`` when its condition never held.
public struct WaitTimedOut: Error, CustomStringConvertible {
    public let what: Comment
    public let timeout: Duration

    public var description: String { "Timed out after \(timeout) waiting until \(what)" }
}

/// Returns as soon as `condition` holds, polling every 5 ms. At `timeout` it records an issue
/// naming `what` and throws ``WaitTimedOut``, so a wait never falls through silently.
///
/// For a wait with no event to await. Runs on the caller's actor, so a `@MainActor` suite's
/// condition may read main-actor state. The deadline costs nothing on a passing run.
public nonisolated(nonsending) func waitUntil(
    _ what: Comment,
    timeout: Duration = .seconds(10),
    sourceLocation: SourceLocation = #_sourceLocation,
    _ condition: () async throws -> Bool
) async throws {
    let deadline = ContinuousClock.now + timeout

    while try await !condition() {
        guard ContinuousClock.now < deadline else {
            let error = WaitTimedOut(what: what, timeout: timeout)
            Issue.record("\(error.description)", sourceLocation: sourceLocation)
            throw error
        }

        try await Task.sleep(for: .milliseconds(5))
    }
}
