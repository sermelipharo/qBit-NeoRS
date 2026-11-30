import Testing

struct TorrentFileNodeTests {
    @Test func buildsFoldersFirstWithTotals() {
        let tree = TorrentFileNode.tree([
            TorrentFile(path: "b.txt", size: 1),
            TorrentFile(path: "Subs/S01E10/en.srt", size: 5),
            TorrentFile(path: "Subs/S01E2/en.srt", size: 3),
            TorrentFile(path: "a.mkv", size: 10),
        ])
        #expect(tree.map(\.name) == ["Subs", "a.mkv", "b.txt"])
        let subs = tree[0]
        #expect(subs.isFolder && subs.size == 8 && subs.fileCount == 2)
        #expect(subs.children?.map(\.name) == ["S01E2", "S01E10"])
        #expect(Set(tree.flatMap { [$0.id] + ($0.children ?? []).map(\.id) }).count == 5)
    }

    @Test func capsHostileNesting() {
        let deep = Array(repeating: "d", count: 10_000).joined(separator: "/") + "/f"
        var node = TorrentFileNode.tree([TorrentFile(path: deep, size: 1)])
        var depth = 0
        while let first = node.first, let children = first.children {
            node = children
            depth += 1
        }
        #expect(depth == TorrentFileNode.maxDepth)
        #expect(node.first?.name == "f")
    }
}
