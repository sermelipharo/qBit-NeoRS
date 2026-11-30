import CryptoKit
import Foundation
import Testing

struct TorrentSummaryTests {
    private func bytes(_ text: String) -> Data { Data(text.utf8) }

    @Test func readsAMultiFileTorrent() throws {
        let info = "d5:filesld6:lengthi300e4:pathl3:sub5:b.mkveed4:attr1:p6:lengthi12e4:pathl4:.pad2:12eed"
            + "6:lengthi100e4:pathl5:a.txteee4:name4:Show12:piece lengthi256e6:pieces40:"
            + String(repeating: "x", count: 40) + "7:privatei1ee"
        let file = "d8:announce13:http://a/annc13:announce-listll13:http://a/anncel9:udp://b:1ee"
            + "7:comment5:hello10:created by4:test13:creation datei1700000000e4:info\(info)"
            + "8:url-list12:https://seede"
        let summary = try TorrentSummary(data: bytes(file))

        #expect(summary.name == "Show")
        #expect(summary.files == [TorrentFile(path: "a.txt", size: 100), TorrentFile(path: "sub/b.mkv", size: 300)])
        #expect(summary.totalSize == 400)
        #expect(summary.pieceCount == 2)
        #expect(summary.isPrivate)
        #expect(summary.trackers == ["http://a/annc", "udp://b:1"])
        #expect(summary.webSeeds == ["https://seed"])
        #expect(summary.comment == "hello")
        #expect(summary.createdBy == "test")
        #expect(summary.creationDate == Date(timeIntervalSince1970: 1_700_000_000))
        let expected = Insecure.SHA1.hash(data: bytes(info)).map { String(format: "%02x", $0) }.joined()
        #expect(summary.infoHashV1 == expected)
        #expect(summary.infoHashV2 == nil)
    }

    @Test func readsAV2FileTree() throws {
        let info = "d9:file treed3:dird1:xd0:d6:lengthi5eeee1:yd0:d6:lengthi7eeee"
            + "12:meta versioni2e4:name1:T12:piece lengthi4ee"
        let summary = try TorrentSummary(data: bytes("d4:info\(info)e"))
        #expect(summary.files.map(\.path) == ["dir/x", "y"])
        #expect(summary.pieceCount == 3)
        #expect(summary.infoHashV1 == nil)
        #expect(summary.infoHashV2 == SHA256.hash(data: bytes(info)).map { String(format: "%02x", $0) }.joined())
    }

    @Test func rejectsMalformedAndHostileInput() {
        for text in ["", "d", "d4:infoi1ee", "d4:infod4:name1:xee trailing", "d4:info99:xe", "i99999999999999999999e", "l-e"] {
            #expect(throws: (any Error).self, "\(text)") { try TorrentSummary(data: bytes(text)) }
        }
        let deep = String(repeating: "l", count: 10_000) + String(repeating: "e", count: 10_000)
        #expect(throws: Bencode.Failure.self) { try Bencode.parse(bytes(deep)) }
    }
}
