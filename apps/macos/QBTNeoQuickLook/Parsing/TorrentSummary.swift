import CryptoKit
import Foundation

/// What the Quick Look preview shows about a `.torrent` file (BEP 3, the
/// BEP 52 v2 file tree, BEP 12 tracker tiers, BEP 19 web seeds).
struct TorrentSummary: Sendable {
    enum Failure: Error {
        case tooLarge
        case notATorrent
    }

    /// Larger files aren't torrents anyone makes; refusing them keeps the
    /// extension's memory bounded.
    static let maxFileSize = 64 << 20

    let name: String
    let files: [TorrentFile]
    let totalSize: Int64
    let pieceLength: Int64
    let pieceCount: Int64
    let isPrivate: Bool
    let infoHashV1: String?
    let infoHashV2: String?
    let trackers: [String]
    let webSeeds: [String]
    let createdBy: String?
    let creationDate: Date?
    let comment: String?

    init(contentsOf url: URL) throws {
        let size = try url.resourceValues(forKeys: [.fileSizeKey]).fileSize ?? 0
        guard size <= Self.maxFileSize else { throw Failure.tooLarge }
        try self.init(data: Data(contentsOf: url))
    }

    init(data: Data) throws {
        let root = try Bencode.parse(data)
        guard let info = root["info"], let span = info.span else { throw Failure.notATorrent }
        let infoBytes = data[data.startIndex + span.lowerBound..<data.startIndex + span.upperBound]

        name = Self.text(info, "name") ?? ""
        let isV2 = info["meta version"]?.integer == 2
        let v1Files = Self.v1Files(info)
        let listed: [TorrentFile] = v1Files ?? (isV2 ? Self.v2Files(info["file tree"]) : nil) ?? []
        files = listed.sorted { $0.path.localizedStandardCompare($1.path) == .orderedAscending }
        totalSize = files.reduce(0) { $0 + max($1.size, 0) }
        pieceLength = max(info["piece length"]?.integer ?? 0, 0)
        if let pieces = info["pieces"]?.data {
            pieceCount = Int64(pieces.count / 20)
        } else if pieceLength > 0 {
            pieceCount = (totalSize + pieceLength - 1) / pieceLength
        } else {
            pieceCount = 0
        }
        isPrivate = info["private"]?.integer == 1
        infoHashV1 = info["pieces"] != nil ? Self.hex(Insecure.SHA1.hash(data: infoBytes)) : nil
        infoHashV2 = isV2 ? Self.hex(SHA256.hash(data: infoBytes)) : nil

        let tiers = root["announce-list"]?.list?.compactMap(\.list).flatMap { $0 }.compactMap(\.string) ?? []
        trackers = Self.unique(tiers.isEmpty ? [root["announce"]?.string].compactMap { $0 } : tiers)
        let seeds = root["url-list"].flatMap { $0.list?.compactMap(\.string) ?? $0.string.map { [$0] } } ?? []
        webSeeds = Self.unique(seeds)
        createdBy = Self.text(root, "created by")
        creationDate = root["creation date"]?.integer.flatMap { $0 > 0 ? Date(timeIntervalSince1970: TimeInterval($0)) : nil }
        comment = Self.text(root, "comment")
    }

    /// `key.utf-8` when present (older clients wrote the plain key in the
    /// system's code page), trimmed; nil when empty.
    private static func text(_ dict: Bencode, _ key: String) -> String? {
        let value = (dict["\(key).utf-8"] ?? dict[key])?.string?.trimmingCharacters(in: .whitespacesAndNewlines)
        return value?.isEmpty == false ? value : nil
    }

    private static func v1Files(_ info: Bencode) -> [TorrentFile]? {
        guard let list = info["files"]?.list else {
            guard let length = info["length"]?.integer else { return nil }
            return [TorrentFile(path: text(info, "name") ?? "", size: length)]
        }
        return list.compactMap { file in
            // Padding files of hybrid torrents aren't the creator's files.
            if file["attr"]?.string?.contains("p") == true { return nil }
            let parts = (file["path.utf-8"] ?? file["path"])?.list?.compactMap(\.string) ?? []
            guard !parts.isEmpty else { return nil }
            return TorrentFile(path: parts.joined(separator: "/"), size: file["length"]?.integer ?? 0)
        }
    }

    /// BEP 52: nested dictionaries keyed by path component; a file is the
    /// entry under the empty key.
    private static func v2Files(_ tree: Bencode?) -> [TorrentFile]? {
        guard let tree else { return nil }
        var out: [TorrentFile] = []
        func walk(_ node: Bencode, _ path: [String]) {
            guard let entries = node.entries else { return }
            if let file = entries[""], !path.isEmpty {
                out.append(TorrentFile(path: path.joined(separator: "/"), size: file["length"]?.integer ?? 0))
                return
            }
            for (component, child) in entries where !component.isEmpty {
                walk(child, path + [component])
            }
        }
        walk(tree, [])
        return out
    }

    private static func unique(_ values: [String]) -> [String] {
        var seen = Set<String>()
        return values.map { $0.trimmingCharacters(in: .whitespaces) }.filter { !$0.isEmpty && seen.insert($0).inserted }
    }

    private static func hex(_ digest: some Digest) -> String {
        digest.map { String(format: "%02x", $0) }.joined()
    }
}
