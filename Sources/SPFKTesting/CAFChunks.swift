// Copyright Ryan Francesconi. All Rights Reserved. Revision History at https://github.com/ryanfrancesconi/spfk-testing

import Foundation

/// A Core Audio Format file's chunks, read without any metadata library or Core Audio: the chunk
/// list, `info` strings, and the markers and regions of every `mark` and `regn` chunk with their
/// names from `strg`.
public struct CAFChunks: Equatable, Sendable {
    public enum ReadError: Error, Equatable {
        case notCAF

        /// `data` declares size -1: it runs to the end of the file.
        case unfinished

        case malformed(String)
    }

    /// One chunk: its four-character code and its payload. CAF pads nothing.
    public struct Chunk: Equatable, Sendable {
        public let id: String
        public let payload: Data

        public init(id: String, payload: Data) {
            self.id = id
            self.payload = payload
        }
    }

    /// One marker. `type` is empty for a generic marker, whose stored type is 0.
    public struct Marker: Equatable, Sendable {
        public let type: String
        public let frame: Double
        public let id: UInt32
        public let name: String?
    }

    public struct Region: Equatable, Sendable {
        public let id: UInt32
        public let flags: UInt32
        public let name: String?
        public let markers: [Marker]
    }

    /// In file order.
    public let chunks: [Chunk]

    /// Throws unless the chunks end exactly at the end of the file.
    public init(_ data: Data) throws {
        let data = Data(data)
        guard data.count >= 8, data.starts(with: Data("caff".utf8)) else { throw ReadError.notCAF }

        var chunks: [Chunk] = []
        var offset = 8

        while offset < data.count {
            guard offset + 12 <= data.count else { throw ReadError.malformed("\(data.count - offset) bytes left at \(offset)") }

            let id = Self.fourCC(data.dropFirst(offset).prefix(4))
            let size = Int64(bitPattern: Self.integer(data, at: offset + 4))

            if id == "data", size == -1 { throw ReadError.unfinished }
            guard size >= 0, size <= data.count - offset - 12 else {
                throw ReadError.malformed("chunk \(id) of \(size) bytes at \(offset) overruns \(data.count)")
            }

            chunks.append(Chunk(id: id, payload: data.subdata(in: offset + 12 ..< offset + 12 + Int(size))))
            offset += 12 + Int(size)
        }

        self.chunks = chunks
    }

    public init(contentsOf url: URL) throws {
        try self.init(Data(contentsOf: url))
    }

    /// The first chunk with this code.
    public func first(_ id: String) -> Chunk? {
        chunks.first { $0.id == id }
    }

    /// Every payload under this code, in file order.
    public func payloads(_ id: String) -> [Data] {
        chunks.filter { $0.id == id }.map(\.payload)
    }

    /// `desc`'s sample rate.
    public var sampleRate: Double? {
        guard let description = first("desc"), description.payload.count >= 8 else { return nil }
        return Double(bitPattern: Self.integer(description.payload, at: 0))
    }

    /// The first `info` chunk's pairs in stored order, those with an empty value included.
    public func infoStrings() throws -> [(key: String, value: String)] {
        guard let payload = first("info")?.payload else { return [] }
        guard payload.count >= 4 else { throw ReadError.malformed("info of \(payload.count) bytes") }

        let count = Int(Self.integer(payload, at: 0) as UInt32)
        let strings = payload.dropFirst(4).split(separator: 0, omittingEmptySubsequences: false).map { String(decoding: $0, as: UTF8.self) }
        guard strings.count == count * 2 + 1 else { throw ReadError.malformed("info declares \(count) pairs in \(strings.count - 1) strings") }

        return (0 ..< count).map { (strings[$0 * 2], strings[$0 * 2 + 1]) }
    }

    /// Each `mark` chunk's markers, in file order.
    public func markerLists() throws -> [[Marker]] {
        let names = try names()

        return try payloads("mark").map { payload in
            guard payload.count >= 8 else { throw ReadError.malformed("mark of \(payload.count) bytes") }
            return try Self.markers(in: payload, at: 8, count: Int(Self.integer(payload, at: 4) as UInt32), names: names)
        }
    }

    /// Every `regn` chunk's regions, in file order.
    public func regions() throws -> [Region] {
        let names = try names()

        return try payloads("regn").flatMap { payload in
            guard payload.count >= 8 else { throw ReadError.malformed("regn of \(payload.count) bytes") }
            var offset = 8

            return try (0 ..< Int(Self.integer(payload, at: 4) as UInt32)).map { _ in
                guard offset + 12 <= payload.count else { throw ReadError.malformed("regn overruns \(payload.count) bytes") }

                let id: UInt32 = Self.integer(payload, at: offset)
                let count = Int(Self.integer(payload, at: offset + 8) as UInt32)
                let markers = try Self.markers(in: payload, at: offset + 12, count: count, names: names)
                defer { offset += 12 + count * markerSize }

                return Region(id: id, flags: Self.integer(payload, at: offset + 4), name: names[id], markers: markers)
            }
        }
    }

    /// `strg`'s strings by ID.
    public func names() throws -> [UInt32: String] {
        try payloads("strg").reduce(into: [:]) { names, payload in
            guard payload.count >= 4 else { throw ReadError.malformed("strg of \(payload.count) bytes") }

            let count = Int(Self.integer(payload, at: 0) as UInt32)
            let strings = 4 + count * 12
            guard strings <= payload.count else { throw ReadError.malformed("strg declares \(count) names in \(payload.count) bytes") }

            for index in 0 ..< count {
                let entry = 4 + index * 12
                let start = Int(Self.integer(payload, at: entry + 4) as UInt64)
                guard start < payload.count - strings else { throw ReadError.malformed("strg name at \(start) overruns") }
                names[Self.integer(payload, at: entry)] = String(decoding: payload.dropFirst(strings + start).prefix { $0 != 0 }, as: UTF8.self)
            }
        }
    }

    // MARK: - Helpers

    private static func markers(in payload: Data, at start: Int, count: Int, names: [UInt32: String]) throws -> [Marker] {
        guard start + count * markerSize <= payload.count else { throw ReadError.malformed("\(count) markers overrun \(payload.count) bytes") }

        return (0 ..< count).map { index in
            let offset = start + index * markerSize
            let id: UInt32 = integer(payload, at: offset + 12)
            let type: UInt32 = integer(payload, at: offset)

            return Marker(
                type: type == 0 ? "" : fourCC(payload.dropFirst(offset).prefix(4)),
                frame: Double(bitPattern: integer(payload, at: offset + 4)),
                id: id,
                name: names[id]
            )
        }
    }

    private static func fourCC(_ bytes: Data) -> String {
        String(bytes.map { Character(Unicode.Scalar($0)) })
    }

    /// Big-endian; `data` starts at index 0.
    private static func integer<T: FixedWidthInteger>(_ data: Data, at offset: Int) -> T {
        data.dropFirst(offset).prefix(MemoryLayout<T>.size).reduce(0) { $0 << 8 | T($1) }
    }
}

/// `CAFMarker`'s stored size.
private let markerSize = 28
