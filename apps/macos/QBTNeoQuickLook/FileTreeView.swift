import AppKit
import SwiftUI

/// The torrent's content as a folder tree: click a folder to open or close
/// it; Option-click opens or closes everything under it, as in Finder. Only
/// the visible rows are laid out, so a torrent with many files stays quick.
struct FileTreeView: View {
    let roots: [TorrentFileNode]

    @State private var expanded: Set<Int> = []
    @State private var icons = FileIcons()

    init(roots: [TorrentFileNode]) {
        self.roots = roots
        // A torrent with one top folder starts with it open.
        let first = roots.count == 1 && roots[0].isFolder ? [roots[0].id] : []
        _expanded = State(initialValue: Set(first))
    }

    var body: some View {
        LazyVStack(spacing: 0) {
            ForEach(Array(visibleRows.enumerated()), id: \.element.node.id) { index, row in
                FileTreeRow(node: row.node, depth: row.depth, isExpanded: expanded.contains(row.node.id),
                            icon: icons.icon(for: row.node)) {
                    toggle(row.node, recursively: NSEvent.modifierFlags.contains(.option))
                }
                .background(index.isMultiple(of: 2) ? Color.clear : Color.primary.opacity(0.035), in: .rect(cornerRadius: 4))
            }
        }
    }

    private struct VisibleRow {
        let node: TorrentFileNode
        let depth: Int
    }

    private var visibleRows: [VisibleRow] {
        var rows: [VisibleRow] = []
        func add(_ nodes: [TorrentFileNode], _ depth: Int) {
            for node in nodes {
                rows.append(VisibleRow(node: node, depth: depth))
                if let children = node.children, expanded.contains(node.id) {
                    add(children, depth + 1)
                }
            }
        }
        add(roots, 0)
        return rows
    }

    private func toggle(_ node: TorrentFileNode, recursively: Bool) {
        guard node.isFolder else { return }
        let open = !expanded.contains(node.id)
        var ids = [node.id]
        if recursively {
            func collect(_ nodes: [TorrentFileNode]) {
                for child in nodes where child.isFolder {
                    ids.append(child.id)
                    collect(child.children ?? [])
                }
            }
            collect(node.children ?? [])
        }
        withAnimation(.snappy(duration: 0.2)) {
            if open { expanded.formUnion(ids) } else { expanded.subtract(ids) }
        }
    }
}
