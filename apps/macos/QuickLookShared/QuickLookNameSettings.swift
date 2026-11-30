import Foundation

/// How the app parses torrent names, handed to the Quick Look extension (which
/// can't read the app's preferences) as a file in the App Group container.
/// The app writes it whenever the rules or the switches change.
struct QuickLookNameSettings: Codable, Equatable, Sendable {
    var enabled = true
    var yearAsTag = true
    /// Edited rules; nil while the built-in rules apply.
    var rules: [NameRule]?

    static let fileName = "quicklook-names.json"
    static let maxEncodedSize = 1 << 20

    static var fileURL: URL? {
        QuickLookContainer.url?.appending(path: fileName)
    }

    /// The saved settings, or the defaults when there are none.
    static func load(from url: URL? = fileURL) -> Self {
        guard let url,
              let size = try? url.resourceValues(forKeys: [.fileSizeKey]).fileSize, size <= maxEncodedSize,
              let data = try? Data(contentsOf: url),
              let settings = try? JSONDecoder().decode(Self.self, from: data)
        else { return Self() }
        return settings
    }

    func save(to url: URL? = Self.fileURL) {
        guard let url, Self.load(from: url) != self, let data = try? JSONEncoder().encode(self) else { return }
        try? data.write(to: url, options: .atomic)
    }

    /// The rules to parse with: edited ones that still validate, else the built-in ones.
    var effectiveRules: [NameRule] {
        guard let rules, !rules.isEmpty else { return NameRuleDefaults.rules }
        return rules.filter { $0.isEnabled && NameRuleValidator.issue($0) == nil }
    }
}
