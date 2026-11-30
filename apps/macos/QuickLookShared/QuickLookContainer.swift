import Foundation

/// The App Group folder the app and the Quick Look extension share.
enum QuickLookContainer {
    static var url: URL? {
        let group = Bundle.main.object(forInfoDictionaryKey: "QBTAppGroup") as? String ?? ""
        guard !group.isEmpty else { return nil }
        return FileManager.default.containerURL(forSecurityApplicationGroupIdentifier: group)
    }
}
