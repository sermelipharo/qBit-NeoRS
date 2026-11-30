import Foundation

/// How the Quick Look extension asks the running app whether it has a
/// torrent. The sandboxed extension can read the App Group folder but not
/// write to it, so the question travels in the Darwin notification itself:
/// the extension sets the first 64 bits of the info hash as the state of
/// `queryNotification` and posts it. The app writes
/// `QuickLook/<key>.json` (an `Answer`) and posts `answerNotification(key)`.
/// The app does nothing until asked and tells only about the torrent asked.
enum QuickLookStatusExchange {
    static let queryNotification = "mk.lex.qbitneors.quicklook.query"
    static let maxFileSize = 4096
    /// Answers nobody collected are removed after this long.
    static let answerLifetime: TimeInterval = 60

    struct Answer: Codable, Sendable {
        /// nil when the torrent isn't in the list.
        var status: QuickLookTorrentStatus?
    }

    /// The first 16 hexadecimal digits of an info hash, as a number.
    static func key(_ hash: String) -> UInt64? {
        guard hash.utf8.count >= 16 else { return nil }
        return UInt64(hash.prefix(16), radix: 16)
    }

    /// The key as 16 lowercase hexadecimal digits (an info hash's prefix).
    static func prefix(_ key: UInt64) -> String {
        let digits = String(key, radix: 16)
        return String(repeating: "0", count: 16 - digits.count) + digits
    }

    static func answerNotification(_ key: UInt64) -> String {
        "mk.lex.qbitneors.quicklook.answer.\(prefix(key))"
    }

    static var directory: URL? {
        QuickLookContainer.url?.appending(path: "QuickLook", directoryHint: .isDirectory)
    }

    static func answerURL(_ key: UInt64) -> URL? {
        directory?.appending(path: "\(prefix(key)).json")
    }

    /// The answer the app wrote; nil when missing, too large or malformed.
    static func readAnswer(_ key: UInt64) -> Answer? {
        guard let url = answerURL(key),
              let size = try? url.resourceValues(forKeys: [.fileSizeKey]).fileSize, size <= maxFileSize,
              let data = try? Data(contentsOf: url) else { return nil }
        return try? JSONDecoder().decode(Answer.self, from: data)
    }
}
