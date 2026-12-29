// Copyright Ryan Francesconi. All Rights Reserved. Revision History at https://github.com/ryanfrancesconi/spfk-testing

import Foundation

/// One case of a regression run, as compared against a baseline.
///
/// `id` is the key a baseline is stored under, so renaming a case orphans its history.
public struct RegressionCase: Codable, Sendable, Equatable {
    public enum Status: String, Codable, Sendable {
        case ok
        case skipped
        case failed
    }

    public let id: String
    public let status: Status
    public let medianMs: Double?
    public let minMs: Double?
    public let maxMs: Double?
    public let n: Int?

    /// What the case processed - rows read, results returned. A case that got faster by doing
    /// less work shows up here rather than as an improvement.
    public let count: Int?

    /// Why a case was skipped or failed.
    public let note: String?

    // Each counter is its own median over the iterations, and absent when it could not be read.
    public let cpuMs: Double?
    public let instructions: UInt64?
    public let instructionsMin: UInt64?
    public let instructionsMax: UInt64?
    public let cycles: UInt64?

    /// The share of `cycles` spent on performance cores, from 0 to 1.
    public let pCoreShare: Double?

    init(id: String, status: Status, samples: BenchSamples? = nil, count: Int? = nil, note: String?) {
        self.id = id
        self.status = status
        medianMs = samples?.median
        minMs = samples?.min
        maxMs = samples?.max
        n = samples?.values.count
        self.count = count
        self.note = note
        cpuMs = samples?.medianUsage(\.cpuMs)
        instructions = samples?.medianUsage(\.instructions)
        instructionsMin = samples?.usage?.map(\.instructions).min()
        instructionsMax = samples?.usage?.map(\.instructions).max()
        cycles = samples?.medianUsage(\.cycles)
        pCoreShare = samples?.medianUsage(\.performanceCoreShare)
    }
}

/// A regression run's cases, written as JSON for a script to compare against a baseline.
public struct RegressionRun: Sendable {
    public let bench: String
    public private(set) var cases: [RegressionCase] = []

    private let thermalStart = ProcessInfo.processInfo.thermalState

    public init(bench: String) {
        self.bench = bench
    }

    /// Times `body`, which returns the count of what it processed, after `warmup` discarded runs.
    /// A throw is recorded as a failed case rather than propagated, so one case cannot hide the rest.
    ///
    /// `note` is read once the samples are taken, and is recorded but never compared.
    public mutating func measure<T>(
        _ id: String,
        iterations: Int = 7,
        warmup: Int = 1,
        prepare: () async throws -> T,
        note: () -> String? = { nil },
        _ body: (T) async throws -> Int
    ) async {
        if let selected = Self.selectedCases, !selected.contains(where: id.contains) {
            skip(id, note: "not in SPFK_BENCH_CASES")
            return
        }

        var count = 0

        do {
            let samples = try await sample(iterations: iterations, warmup: warmup, prepare: prepare) { input in
                count = try await body(input)
            }

            let note = note()

            let measured = RegressionCase(id: id, status: .ok, samples: samples, count: count, note: note)
            cases.append(measured)
            log(formatted(id, samples) + "  count=\(count)" + counters(measured) + (note.map { "  \($0)" } ?? ""))
            if Self.logsEachSample { log(inOrder(samples)) }
        } catch {
            fail(id, note: String(describing: error))
        }
    }

    public mutating func measure(
        _ id: String,
        iterations: Int = 7,
        warmup: Int = 1,
        _ body: () async throws -> Int
    ) async {
        await measure(id, iterations: iterations, warmup: warmup, prepare: {}, { _ in try await body() })
    }

    public mutating func skip(_ id: String, note: String) {
        cases.append(RegressionCase(id: id, status: .skipped, note: note))
        log("  \(id): skipped - \(note)")
    }

    public mutating func fail(_ id: String, note: String) {
        cases.append(RegressionCase(id: id, status: .failed, note: note))
        log("  \(id): FAILED - \(note)")
    }

    // MARK: - Output

    public var configuration: String {
        #if DEBUG
            "debug"
        #else
            "release"
        #endif
    }

    public func jsonData() throws -> Data {
        let encoder = JSONEncoder()
        encoder.keyEncodingStrategy = .convertToSnakeCase
        encoder.outputFormatting = [.prettyPrinted, .sortedKeys]
        return try encoder.encode(Document(
            bench: bench, configuration: configuration, cases: cases,
            thermalStart: thermalStart.benchName, thermalEnd: ProcessInfo.processInfo.thermalState.benchName
        ))
    }

    /// Writes to the path following `--json` in `arguments`, or to standard output when absent.
    public func write(arguments: [String] = CommandLine.arguments) throws {
        let data = try jsonData()

        if let flag = arguments.firstIndex(of: "--json"), arguments.indices.contains(flag + 1) {
            try data.write(to: URL(fileURLWithPath: arguments[flag + 1]), options: .atomic)
        } else {
            FileHandle.standardOutput.write(data)
            FileHandle.standardOutput.write(Data("\n".utf8))
        }
    }

    private func counters(_ measured: RegressionCase) -> String {
        guard let instructions = measured.instructions else { return "" }
        let share = measured.pCoreShare.map { String(format: "  p=%.2f", $0) } ?? ""
        return String(format: "  instr=%.2fM", Double(instructions) / 1_000_000) + share
    }

    /// `SPFK_BENCH_CASES=append,replace` measures only the cases whose id holds one of the names.
    /// Setup outside `measure` still runs, and a skipped case leaves the library as it found it.
    private static let selectedCases = ProcessInfo.processInfo.environment["SPFK_BENCH_CASES"]?
        .split(separator: ",").map(String.init)

    /// `SPFK_BENCH_SAMPLES=1` logs every sample in the order taken; the record keeps only their range.
    private static let logsEachSample = ProcessInfo.processInfo.environment["SPFK_BENCH_SAMPLES"] == "1"

    private func inOrder(_ samples: BenchSamples) -> String {
        samples.values.enumerated().map { index, ms in
            let instructions = samples.usage.map { String(format: "  instr=%.2fM", Double($0[index].instructions) / 1_000_000) } ?? ""
            return String(format: "      sample %d  %8.1f ms", index + 1, ms) + instructions
        }.joined(separator: "\n")
    }

    /// Progress goes to standard error so standard output can carry the JSON alone.
    private func log(_ line: String) {
        FileHandle.standardError.write(Data((line + "\n").utf8))
    }

    private struct Document: Encodable {
        let bench: String
        let configuration: String
        let cases: [RegressionCase]
        let thermalStart: String
        let thermalEnd: String
    }
}

extension ProcessInfo.ThermalState {
    fileprivate var benchName: String {
        switch self {
        case .nominal: "nominal"
        case .fair: "fair"
        case .serious: "serious"
        case .critical: "critical"
        @unknown default: "unknown (\(rawValue))"
        }
    }
}
