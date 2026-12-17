// Copyright Ryan Francesconi. All Rights Reserved.

import Foundation
import SPFKTesting
import Testing

@MainActor
@Suite
struct WaitUntilTests {
    @MainActor
    final class Flag {
        var isSet = false
    }

    @Test func returnsAsSoonAsAMainActorConditionHolds() async throws {
        let flag = Flag()

        let setter = Task { @MainActor in
            try await Task.sleep(for: .milliseconds(20))
            flag.isSet = true
        }

        let started = ContinuousClock.now
        try await waitUntil("the flag is set", timeout: .seconds(30)) { flag.isSet }

        #expect(ContinuousClock.now - started < .seconds(15))
        try await setter.value
    }

    @Test func takesAnAsyncCondition() async throws {
        let count = Locked(0)

        try await waitUntil("the count reaches 3") {
            await Task.yield()
            count.withLock { $0 += 1 }
            return count.value >= 3
        }

        #expect(count.value == 3)
    }

    @Test func recordsAnIssueByNameAndThrowsAtItsDeadline() async {
        let threwTimeout = Locked(false)

        await withKnownIssue {
            do {
                try await waitUntil("the impossible happens", timeout: .milliseconds(30)) { false }
            } catch is WaitTimedOut {
                threwTimeout.withLock { $0 = true }
            } catch {}
        } matching: { issue in
            issue.comments.contains { $0.rawValue.contains("the impossible happens") }
        }

        #expect(threwTimeout.value)
    }
}
