import SwiftUI

/// One row of `FileTreeView`: disclosure chevron (folders), Finder icon,
/// name, and size (folders also show their file count).
struct FileTreeRow: View {
    let node: TorrentFileNode
    let depth: Int
    let isExpanded: Bool
    let icon: NSImage
    let toggle: () -> Void

    private static let indent: CGFloat = 16

    var body: some View {
        HStack(spacing: 6) {
            Image(systemName: Symbol.chevronRight)
                .font(.caption.weight(.semibold))
                .foregroundStyle(.secondary)
                .rotationEffect(.degrees(isExpanded ? 90 : 0))
                .frame(width: 12)
                .opacity(node.isFolder ? 1 : 0)
            Image(nsImage: icon)
                .resizable()
                .frame(width: 16, height: 16)
                .accessibilityHidden(true)
            Text(verbatim: node.name)
                .lineLimit(1)
                .truncationMode(.middle)
                .help(node.name)
            Spacer(minLength: 12)
            if node.isFolder {
                Text("\(node.fileCount) files")
                    .foregroundStyle(.tertiary)
            }
            Text(UnitFormatter.size(node.size))
                .foregroundStyle(.secondary)
                .monospacedDigit()
        }
        .padding(.leading, CGFloat(depth) * Self.indent + 4)
        .padding(.trailing, 6)
        .frame(height: 24)
        .contentShape(.rect)
        .onTapGesture(perform: toggle)
        .accessibilityElement(children: .combine)
        .accessibilityAddTraits(node.isFolder ? .isButton : [])
        .accessibilityValue(node.isFolder ? Text(isExpanded ? "Expanded" : "Collapsed") : Text(verbatim: ""))
    }
}
