import Foundation
import notify
import OSLog
import Synchronization

/// Asks the running app whether it has the previewed torrent
/// (`QuickLookStatusExchange`).
enum TorrentStatusRequest {
    /// Without the app running nobody answers; the preview shows no status
    /// then, and it never waits for this.
    static let timeout: TimeInterval = 2
    private static let log = Logger(subsystem: "mk.lex.qbitneors.quicklook", category: "status")

    /// nil when the app isn't running, doesn't have the torrent, or doesn't answer in time.
    static func status(hash: String) async -> QuickLookTorrentStatus? {
        guard let key = QuickLookStatusExchange.key(hash) else { return nil }
        guard await waitForAnswer(key) else {
            log.debug("no answer")
            return nil
        }
        return QuickLookStatusExchange.readAnswer(key)?.status
    }

    /// Listens for the answer, posts the query, and waits up to `timeout`.
    private static func waitForAnswer(_ key: UInt64) async -> Bool {
        let once = Once()
        var answerToken: Int32 = 0
        let result = await withCheckedContinuation { (continuation: CheckedContinuation<Bool, Never>) in
            let finish: @Sendable (Bool) -> Void = { value in
                if once.claim() { continuation.resume(returning: value) }
            }
            let registered = notify_register_dispatch(QuickLookStatusExchange.answerNotification(key), &answerToken, .global()) { _ in
                finish(true)
            }
            guard registered == NOTIFY_STATUS_OK, post(key) else {
                finish(false)
                return
            }
            DispatchQueue.global().asyncAfter(deadline: .now() + timeout) { finish(false) }
        }
        notify_cancel(answerToken)
        return result
    }

    /// Posts the query with `key` as its state.
    private static func post(_ key: UInt64) -> Bool {
        var token: Int32 = 0
        guard notify_register_check(QuickLookStatusExchange.queryNotification, &token) == NOTIFY_STATUS_OK else { return false }
        defer { notify_cancel(token) }
        guard notify_set_state(token, key) == NOTIFY_STATUS_OK else { return false }
        return notify_post(QuickLookStatusExchange.queryNotification) == NOTIFY_STATUS_OK
    }

    private final class Once: Sendable {
        private let done = Mutex(false)

        /// True the first time only.
        func claim() -> Bool {
            done.withLock { done in
                defer { done = true }
                return !done
            }
        }
    }
}
