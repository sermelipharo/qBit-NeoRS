import Foundation

/// A torrent's place in the app's list, as the Quick Look preview shows it:
/// the state symbol, color and word as on the cards, and the progress.
struct QuickLookTorrentStatus: Codable, Equatable, Sendable {
    var symbol: String
    var status: String
    var progress: Double
    /// Downloaded of total, e.g. "1.2 GiB of 4.0 GiB", or the size when done.
    var sizeText: String
    /// The state color as sRGB components, for light and dark appearance.
    var lightColor: [Double]
    var darkColor: [Double]
}
