import Foundation

/// Features kept out of releases until the owner decides otherwise. Each is
/// off unless switched on with `defaults write mk.lex.qbitneors <key> -bool YES`.
enum ExperimentalFeatures {
    /// "Identify As" for trackers (Trackers tab menu, Settings › Privacy):
    /// many private trackers ban client spoofing.
    static var trackerIdentities: Bool { UserDefaults.standard.bool(forKey: "ExperimentalTrackerIdentities") }
}
