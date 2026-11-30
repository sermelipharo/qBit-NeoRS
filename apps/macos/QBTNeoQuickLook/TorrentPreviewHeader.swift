import SwiftUI

/// The torrent's name as the cards show it: the content kind symbol, the
/// parsed title (semibold) and the name's tags, then the original name and
/// the totals.
struct TorrentPreviewHeader: View {
    let name: String
    let parsed: ParsedName
    let fileCount: Int
    let totalSize: Int64

    var body: some View {
        HStack(alignment: .firstTextBaseline, spacing: 10) {
            Image(systemName: parsed.kind.symbol)
                .font(.title2)
                .foregroundStyle(.secondary)
                .help(parsed.kind.title)
                .accessibilityLabel(parsed.kind.title)
            VStack(alignment: .leading, spacing: 8) {
                Text(verbatim: parsed.title.isEmpty ? name : parsed.title)
                    .font(.title2.weight(.semibold))
                    .lineLimit(3)
                if !parsed.chips.isEmpty {
                    ChipFlowLayout {
                        ForEach(Array(parsed.chips.enumerated()), id: \.offset) { _, chip in
                            NameChipLabel(chip)
                        }
                    }
                }
                VStack(alignment: .leading, spacing: 2) {
                    if parsed.title != name {
                        Text(verbatim: name)
                            .lineLimit(2)
                            .truncationMode(.middle)
                    }
                    Text("\(fileCount) files, \(UnitFormatter.size(totalSize))")
                }
                .font(.callout)
                .foregroundStyle(.secondary)
            }
        }
    }
}
