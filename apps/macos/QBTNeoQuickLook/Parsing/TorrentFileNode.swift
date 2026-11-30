import Foundation

/// A file or folder of a torrent's content tree. Folders carry the total size
/// and file count of everything under them.
struct TorrentFileNode: Identifiable, Sendable {
    let id: Int
    let name: String
    let size: Int64
    let fileCount: Int
    /// nil for a file; folders come first, then files, each by name.
    let children: [Self]?

    static let maxDepth = 32

    var isFolder: Bool { children != nil }

    /// The top level of the tree made from `files` (paths split on "/").
    static func tree(_ files: [TorrentFile]) -> [Self] {
        let root = Builder()
        for file in files {
            var folder = root
            let parts = file.path.split(separator: "/", omittingEmptySubsequences: true).map(String.init)
            guard let fileName = parts.last else { continue }
            // A crafted path can't nest deeper than this (the build recurses).
            for part in parts.dropLast().prefix(Self.maxDepth) {
                folder = folder.folder(part)
            }
            folder.files.append((fileName, max(file.size, 0)))
        }
        var nextID = 0
        return root.nodes(&nextID)
    }

    private final class Builder {
        var folders: [String: Builder] = [:]
        var order: [String] = []
        var files: [(String, Int64)] = []

        func folder(_ name: String) -> Builder {
            if let existing = folders[name] { return existing }
            let made = Builder()
            folders[name] = made
            order.append(name)
            return made
        }

        func nodes(_ nextID: inout Int) -> [TorrentFileNode] {
            var out: [TorrentFileNode] = []
            for name in order.sorted(by: Self.byName) {
                let children = folders[name]?.nodes(&nextID) ?? []
                out.append(TorrentFileNode(id: Self.take(&nextID), name: name, size: children.reduce(0) { $0 + $1.size },
                                           fileCount: children.reduce(0) { $0 + $1.fileCount }, children: children))
            }
            for (name, size) in files.sorted(by: { Self.byName($0.0, $1.0) }) {
                out.append(TorrentFileNode(id: Self.take(&nextID), name: name, size: size, fileCount: 1, children: nil))
            }
            return out
        }

        private static func byName(_ lhs: String, _ rhs: String) -> Bool {
            lhs.localizedStandardCompare(rhs) == .orderedAscending
        }

        private static func take(_ nextID: inout Int) -> Int {
            defer { nextID += 1 }
            return nextID
        }
    }
}
