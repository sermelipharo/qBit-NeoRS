import AppKit
import UniformTypeIdentifiers

/// Finder's icons by file extension, looked up once each.
@MainActor
final class FileIcons {
    private var byExtension: [String: NSImage] = [:]
    private lazy var folder = NSWorkspace.shared.icon(for: .folder)

    func icon(for node: TorrentFileNode) -> NSImage {
        if node.isFolder { return folder }
        let ext = (node.name as NSString).pathExtension.lowercased()
        if let cached = byExtension[ext] { return cached }
        let image = NSWorkspace.shared.icon(for: UTType(filenameExtension: ext) ?? .data)
        if byExtension.count < 512 { byExtension[ext] = image }
        return image
    }
}
