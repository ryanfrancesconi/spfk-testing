// Copyright Ryan Francesconi. All Rights Reserved. Revision History at https://github.com/ryanfrancesconi/spfk-testing

import Foundation

/// The files this process holds open. The only way to observe that a reader released its file:
/// deleting a file that is still open throws nothing.
public enum OpenFileDescriptors {
    /// Paths of every open descriptor in this process, from `/dev/fd` resolved through `F_GETPATH`.
    public static func paths() -> [String] {
        guard let entries = try? FileManager.default.contentsOfDirectory(atPath: "/dev/fd") else { return [] }

        return entries.compactMap { entry in
            guard let descriptor = Int32(entry) else { return nil }

            var buffer = [CChar](repeating: 0, count: Int(PATH_MAX))
            guard fcntl(descriptor, F_GETPATH, &buffer) != -1 else { return nil }

            // Through the pointer, which `F_GETPATH`'s null termination satisfies. The `[CChar]`
            // overload is deprecated and would take the whole fixed-size buffer, nulls included.
            return buffer.withUnsafeBufferPointer { $0.baseAddress.map { String(cString: $0) } }
        }
    }

    /// The suffixes held open for `fileURL`, one per descriptor: `""` for the file itself, `-wal`
    /// and `-shm` for a database's log.
    ///
    /// `F_GETPATH` answers through `/private`, which `URL` does not add, so both sides are
    /// normalized rather than compared as written.
    public static func suffixesHeld(for fileURL: URL) -> [String] {
        let prefix = resolved(fileURL.path)

        return paths()
            .map { resolved($0) }
            .filter { $0.hasPrefix(prefix) }
            .map { String($0.dropFirst(prefix.count)) }
            .sorted()
    }

    private static func resolved(_ path: String) -> String {
        path.hasPrefix("/private") ? String(path.dropFirst("/private".count)) : path
    }
}
