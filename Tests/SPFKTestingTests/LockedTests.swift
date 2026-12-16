// Copyright Ryan Francesconi. All Rights Reserved. Revision History at https://github.com/ryanfrancesconi/spfk-testing

import Foundation
import Testing

@testable import SPFKTesting

struct LockedTests {
    @Test func concurrentAppendsAreAllKept() async {
        let log = Locked<[Int]>([])

        await withTaskGroup(of: Void.self) { group in
            for index in 0 ..< 1000 {
                group.addTask { log.append(index) }
            }
        }

        #expect(log.value.sorted() == Array(0 ..< 1000))
    }

    @Test func concurrentIncrementsAreAllCounted() async {
        let counter = Locked(0)

        await withTaskGroup(of: Void.self) { group in
            for _ in 0 ..< 1000 {
                group.addTask { counter.increment() }
            }
        }

        #expect(counter.value == 1000)
        #expect(counter.increment(by: 5) == 1005)
    }

    /// One acquisition decides and acts, so exactly one of many callers wins.
    @Test func withLockChecksAndChangesInOneStep() async {
        let claimed = Locked(false)
        let winners = Locked(0)

        await withTaskGroup(of: Void.self) { group in
            for _ in 0 ..< 100 {
                group.addTask {
                    let won = claimed.withLock { isClaimed in
                        defer { isClaimed = true }
                        return !isClaimed
                    }
                    if won { winners.increment() }
                }
            }
        }

        #expect(winners.value == 1)
    }

    @Test func setReplacesTheValue() {
        let flag = Locked<Bool?>(nil)
        flag.set(true)
        #expect(flag.value == true)
    }

    /// A continuation taken out under the lock and resumed after it, as a gate does.
    @Test func holdsAContinuationToResumeOutsideTheLock() async {
        let waiter = Locked<CheckedContinuation<Void, Never>?>(nil)

        async let released: Void = withCheckedContinuation { continuation in
            waiter.set(continuation)
        }

        while waiter.value == nil {
            await Task.yield()
        }

        let continuation = waiter.withLock { stored in
            defer { stored = nil }
            return stored
        }
        continuation?.resume()

        await released
        #expect(waiter.value == nil)
    }
}
