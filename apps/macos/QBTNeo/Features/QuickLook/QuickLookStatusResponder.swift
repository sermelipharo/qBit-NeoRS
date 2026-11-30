import AppKit
import notify

/// Answers the Quick Look extension's "is this torrent in the list?" queries
/// (`QuickLookStatusExchange`). Idle until a preview asks; the torrent is
/// read straight from the core, so the answer is current even while the
/// main window is closed. Nothing is answered while the UI is locked.
@MainActor
final class QuickLookStatusResponder {
    private unowned let app: AppModel
    private var token: Int32 = 0
    private var isRegistered = false

    init(app: AppModel) {
        self.app = app
    }

    func start() {
        guard !isRegistered else { return }
        // The sandboxed extension reads answers from here.
        if let directory = QuickLookStatusExchange.directory {
            try? FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        }
        let status = notify_register_dispatch(QuickLookStatusExchange.queryNotification, &token, .main) { [weak self] token in
            var key: UInt64 = 0
            guard notify_get_state(token, &key) == NOTIFY_STATUS_OK else { return }
            MainActor.assumeIsolated { self?.answer(key) }
        }
        isRegistered = status == NOTIFY_STATUS_OK
    }

    func stop() {
        guard isRegistered else { return }
        notify_cancel(token)
        isRegistered = false
    }

    private func answer(_ key: UInt64) {
        guard let client = app.client, !app.lock.isLocked, let url = QuickLookStatusExchange.answerURL(key) else { return }
        let prefix = QuickLookStatusExchange.prefix(key)
        let id = app.transfers.items.first { item in
            [item.id, item.info.infohashV1, item.info.infohashV2].contains { $0.hasPrefix(prefix) }
        }?.id
        Task {
            var answer = QuickLookStatusExchange.Answer()
            if let id, let info = await CoreCall.run({ try? client.torrent(hash: id) }) {
                answer.status = Self.status(TorrentItem(info: info))
            }
            await Task.detached(priority: .userInitiated) {
                Self.removeStaleAnswers()
                if let data = try? JSONEncoder().encode(answer) {
                    try? data.write(to: url, options: .atomic)
                }
            }.value
            notify_post(QuickLookStatusExchange.answerNotification(key))
        }
    }

    nonisolated private static func removeStaleAnswers() {
        guard let directory = QuickLookStatusExchange.directory else { return }
        let files = (try? FileManager.default.contentsOfDirectory(at: directory, includingPropertiesForKeys: [.contentModificationDateKey])) ?? []
        for file in files where file.pathExtension == "json" {
            let modified = (try? file.resourceValues(forKeys: [.contentModificationDateKey]))?.contentModificationDate ?? .distantPast
            if modified.timeIntervalSinceNow < -QuickLookStatusExchange.answerLifetime { try? FileManager.default.removeItem(at: file) }
        }
    }

    /// What the card shows: state symbol, color and word, and progress.
    private static func status(_ item: TorrentItem) -> QuickLookTorrentStatus {
        let sizeText = item.progress >= 1 || item.completed >= item.size
            ? UnitFormatter.size(item.size)
            : String(localized: "cards.sizeOf", defaultValue: "\(UnitFormatter.size(item.completed)) of \(UnitFormatter.size(item.size))",
                     comment: "Card: downloaded of total size")
        return QuickLookTorrentStatus(symbol: item.state.systemImage, status: item.statusText, progress: item.progress, sizeText: sizeText,
                                      lightColor: components(item.state.nsColor, .aqua), darkColor: components(item.state.nsColor, .darkAqua))
    }

    private static func components(_ color: NSColor, _ appearance: NSAppearance.Name) -> [Double] {
        var out: [Double] = [0.5, 0.5, 0.5]
        NSAppearance(named: appearance)?.performAsCurrentDrawingAppearance {
            if let rgb = color.usingColorSpace(.sRGB) {
                out = [rgb.redComponent, rgb.greenComponent, rgb.blueComponent].map(Double.init)
            }
        }
        return out
    }
}
