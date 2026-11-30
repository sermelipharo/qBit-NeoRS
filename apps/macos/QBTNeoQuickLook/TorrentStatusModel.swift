import Observation

/// The previewed torrent's status in the app, filled in when the app answers.
@Observable @MainActor
final class TorrentStatusModel {
    var status: QuickLookTorrentStatus?
}
