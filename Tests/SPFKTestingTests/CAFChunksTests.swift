// Copyright Ryan Francesconi. All Rights Reserved. Revision History at https://github.com/ryanfrancesconi/spfk-testing

import Foundation
import SPFKTesting
import Testing

/// The reader the CAF metadata tests check writes with, which must decline the files Core Audio
/// opens but no strict reader can walk.
struct CAFChunksTests {
    @Test func readsABundledFile() throws {
        let caf = try CAFChunks(contentsOf: TestBundleResources.shared.tabla_caf)

        #expect(caf.chunks.map(\.id) == ["desc", "free", "data", "info"])
        #expect(try caf.infoStrings().map { "\($0.key): \($0.value)" } == ["artist: Soundiro", "comments: Soundiro"])
        #expect(caf.sampleRate == 48000)
    }

    @Test func declinesAFileItsChunksDoNotFill() throws {
        let data = try Data(contentsOf: TestBundleResources.shared.tabla_caf)

        #expect(throws: CAFChunks.ReadError.self) { try CAFChunks(data.dropLast()) }
        #expect(throws: CAFChunks.ReadError.self) { try CAFChunks(data + [0]) }
    }
}
