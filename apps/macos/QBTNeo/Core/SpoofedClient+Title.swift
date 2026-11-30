import Foundation

extension SpoofedClient {
    /// In menu and picker order.
    static let all: [SpoofedClient] = [.qBittorrent, .deluge, .transmission, .rTorrent]

    /// Product name and the version announced (bittorrent/identity.rs); not localized.
    var title: String {
        switch self {
        case .qBittorrent: "qBittorrent 5.3.1"
        case .transmission: "Transmission 4.1.4"
        case .deluge: "Deluge 2.2.0"
        case .rTorrent: "rTorrent 0.9.8"
        }
    }
}
