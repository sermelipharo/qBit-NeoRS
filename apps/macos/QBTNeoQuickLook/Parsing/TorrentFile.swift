/// One file of a torrent, with its path inside the torrent's folder.
struct TorrentFile: Sendable, Hashable {
    let path: String
    let size: Int64
}
