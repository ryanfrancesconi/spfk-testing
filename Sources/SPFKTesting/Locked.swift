// Copyright Ryan Francesconi. All Rights Reserved. Revision History at https://github.com/ryanfrancesconi/spfk-testing

import Foundation
import os

/// A value a test shares with the closures, callbacks and tasks it hands the code under test: a log
/// of what ran, a counter, a flag, a continuation to release later.
///
/// The value lives inside the lock, so the type is checked `Sendable`, with no `NSLock` beside its
/// `var`s and no `@unchecked`. `OSAllocatedUnfairLock` because this package's floor is macOS 13; at 15
/// it becomes a `Mutex` here and no caller changes.
///
/// ```swift
/// let steps = Locked<[String]>([])
/// target.onStep = { steps.append($0) }
/// #expect(steps.value == ["open", "write"])
/// ```
///
/// Resume a continuation or run a stored closure *outside* the lock: take it out in ``withLock(_:)``,
/// act on it after.
public final class Locked<Value: Sendable>: Sendable {
    private let state: OSAllocatedUnfairLock<Value>

    public init(_ value: Value) {
        state = OSAllocatedUnfairLock(initialState: value)
    }

    /// A copy of the value as it is now.
    public var value: Value {
        state.withLock { $0 }
    }

    public func set(_ newValue: Value) {
        state.withLock { $0 = newValue }
    }

    /// Reads or changes the value in one acquisition, so a check and the change it decides are not
    /// split by another thread's write.
    @discardableResult
    public func withLock<R: Sendable>(_ body: @Sendable (inout Value) throws -> R) rethrows -> R {
        try state.withLock(body)
    }
}

extension Locked where Value: RangeReplaceableCollection, Value.Element: Sendable {
    public func append(_ element: Value.Element) {
        state.withLock { $0.append(element) }
    }
}

extension Locked where Value: BinaryInteger {
    /// - Returns: the value after the increment.
    @discardableResult
    public func increment(by amount: Value = 1) -> Value {
        state.withLock { value in
            value += amount
            return value
        }
    }
}
