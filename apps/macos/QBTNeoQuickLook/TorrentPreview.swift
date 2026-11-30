import SwiftUI

/// The Quick Look preview of a `.torrent` file. Everything from the file is
/// shown verbatim (never as Markdown or links).
struct TorrentPreview: View {
    let summary: TorrentSummary
    let parsed: ParsedName
    let tree: [TorrentFileNode]
    let status: TorrentStatusModel

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 20) {
                TorrentPreviewHeader(name: summary.name, parsed: parsed, fileCount: summary.files.count, totalSize: summary.totalSize)
                if let current = status.status {
                    TorrentStatusBanner(status: current)
                        .transition(.opacity)
                }
                details
                if !summary.trackers.isEmpty {
                    TrackerList(title: "Trackers", urls: summary.trackers)
                }
                if !summary.webSeeds.isEmpty {
                    TrackerList(title: "Web Seeds", urls: summary.webSeeds)
                }
                if !tree.isEmpty {
                    VStack(alignment: .leading, spacing: 4) {
                        Text("Files").font(.headline)
                        FileTreeView(roots: tree)
                    }
                }
            }
            .padding(24)
            .frame(maxWidth: .infinity, alignment: .leading)
            .animation(.easeOut(duration: 0.2), value: status.status)
        }
    }

    private var details: some View {
        Grid(alignment: .leadingFirstTextBaseline, horizontalSpacing: 12, verticalSpacing: 6) {
            if summary.pieceCount > 0 {
                row("Pieces", "\(summary.pieceCount.formatted()) × \(UnitFormatter.size(summary.pieceLength))")
            }
            row("Private", summary.isPrivate ? String(localized: "Yes") : String(localized: "No"))
            if let hash = summary.infoHashV1 {
                row("Info hash v1", hash, monospaced: true)
            }
            if let hash = summary.infoHashV2 {
                row("Info hash v2", hash, monospaced: true)
            }
            if let createdBy = summary.createdBy {
                row("Created by", createdBy)
            }
            if let date = summary.creationDate {
                row("Created on", date.formatted(date: .long, time: .shortened))
            }
            if let comment = summary.comment {
                row("Comment", comment)
            }
        }
        .textSelection(.enabled)
    }

    private func row(_ label: LocalizedStringKey, _ value: String, monospaced: Bool = false) -> some View {
        GridRow {
            Text(label)
                .foregroundStyle(.secondary)
                .gridColumnAlignment(.trailing)
            Text(verbatim: value)
                .font(monospaced ? .body.monospaced() : .body)
        }
    }
}
