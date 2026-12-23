// Copyright Ryan Francesconi. All Rights Reserved. Revision History at https://github.com/ryanfrancesconi/spfk-testing

import Foundation
import SQLite3

/// Fixed work that reaches no product code, about 100 ms a run on an M1 Max, so a change in its
/// time is a change in the machine.
///
/// Each returns a value computed from all of the work, the same on every run: it keeps the
/// optimizer from dropping the loop, and as a case's count it shows the work did not change.
enum Calibration {
    /// Resizing either is a new measurement: it needs a new case id.
    private static let loopSteps = 54_000_000
    private static let insertedRows = 400_000

    static func single() -> Int {
        checksum(xorshift(steps: loopSteps, seed: 1))
    }

    /// The same loop once per core, all at the same time.
    static func allCores() async -> Int {
        await withTaskGroup(of: UInt64.self) { group in
            for index in 0 ..< ProcessInfo.processInfo.activeProcessorCount {
                group.addTask { xorshift(steps: loopSteps, seed: UInt64(index + 1)) }
            }
            return await checksum(group.reduce(0) { $0 ^ $1 })
        }
    }

    static func sqlite() throws -> Int {
        var database: OpaquePointer?
        defer { sqlite3_close(database) }
        try check(sqlite3_open(":memory:", &database), database)
        try check(sqlite3_exec(database, "CREATE TABLE t (a INTEGER, b TEXT); BEGIN", nil, nil, nil), database)

        var statement: OpaquePointer?
        defer { sqlite3_finalize(statement) }
        try check(sqlite3_prepare_v2(database, "INSERT INTO t VALUES (?, 'calibration')", -1, &statement, nil), database)

        for row in 0 ..< insertedRows {
            sqlite3_bind_int64(statement, 1, Int64(row))
            guard sqlite3_step(statement) == SQLITE_DONE else { throw Failure(database) }
            sqlite3_reset(statement)
        }

        try check(sqlite3_exec(database, "COMMIT", nil, nil, nil), database)
        return Int(sqlite3_total_changes(database))
    }

    private struct Failure: Error, CustomStringConvertible {
        let description: String

        init(_ database: OpaquePointer?) {
            description = String(cString: sqlite3_errmsg(database))
        }
    }

    private static func check(_ result: Int32, _ database: OpaquePointer?) throws {
        guard result == SQLITE_OK else { throw Failure(database) }
    }

    @inline(never)
    private static func xorshift(steps: Int, seed: UInt64) -> UInt64 {
        var value = seed
        for _ in 0 ..< steps {
            value ^= value << 13
            value ^= value >> 7
            value ^= value << 17
        }
        return value
    }

    private static func checksum(_ value: UInt64) -> Int {
        Int(value & 0xFFFF)
    }
}

extension RegressionRun {
    public enum CalibrationPoint: String, Sendable {
        case start
        case end
    }

    /// Times the calibration work as cases of its own. A suite calls this before its first case and
    /// after its last, so a machine that slowed during the run shows it.
    public mutating func calibrate(_ point: CalibrationPoint) async {
        await measure("calibration.single.\(point.rawValue)") { Calibration.single() }
        await measure("calibration.allcore.\(point.rawValue)") { await Calibration.allCores() }
        await measure("calibration.sqlite.\(point.rawValue)") { try Calibration.sqlite() }
    }
}
