import AppKit
import QuickLookUI
import SwiftUI

/// Quick Look's entry point for `.torrent` files (Finder's space bar,
/// column view and Get Info).
final class TorrentPreviewController: NSViewController, QLPreviewingController {
    override func loadView() {
        view = NSView()
        preferredContentSize = NSSize(width: 640, height: 560)
    }

    func preparePreviewOfFile(at url: URL) async throws {
        let (summary, parsed, tree) = try await Task.detached(priority: .userInitiated) {
            let summary = try TorrentSummary(contentsOf: url)
            return (summary, Self.parse(summary.name), TorrentFileNode.tree(summary.files))
        }.value
        let status = TorrentStatusModel()
        let host = NSHostingView(rootView: TorrentPreview(summary: summary, parsed: parsed, tree: tree, status: status))
        host.translatesAutoresizingMaskIntoConstraints = false
        view.addSubview(host)
        NSLayoutConstraint.activate([
            host.leadingAnchor.constraint(equalTo: view.leadingAnchor),
            host.trailingAnchor.constraint(equalTo: view.trailingAnchor),
            host.topAnchor.constraint(equalTo: view.topAnchor),
            host.bottomAnchor.constraint(equalTo: view.bottomAnchor),
        ])
        // The app's id for the torrent starts like its v1 hash, else its v2 hash.
        if let hash = summary.infoHashV1 ?? summary.infoHashV2 {
            Task {
                status.status = await TorrentStatusRequest.status(hash: hash)
            }
        }
    }

    /// The name parsed with the app's rules and switches, as the cards show it.
    nonisolated private static func parse(_ name: String) -> ParsedName {
        let settings = QuickLookNameSettings.load()
        guard settings.enabled else {
            return .plain(name, kind: ContentKindDetector.kind(fileExtension: (name as NSString).pathExtension) ?? .other)
        }
        return NameParser(rules: settings.effectiveRules, options: .init(yearAsChip: settings.yearAsTag)).parse(name)
    }
}
