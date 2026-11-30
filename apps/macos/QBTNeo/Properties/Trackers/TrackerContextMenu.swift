import AppKit

/// Trackers tab context menu (features.md §2.4.4).
@MainActor
struct TrackerContextMenu {
    let model: AppModel
    let item: TorrentItem
    let ids: Set<String>

    func makeMenu() -> NSMenu {
        let menu = NSMenu.manual()
        let model = model
        let id = item.id
        let ids = ids
        let urls = model.trackerURLs(rowIDs: ids)
        let messages = model.trackerMessages(rowIDs: ids)
        let running = !item.state.isStopped
        menu.addAction(String(localized: "Add Trackers…"), symbol: Symbol.plus) { model.sheet = .addTrackers(id: id) }
        if !urls.isEmpty {
            menu.addAction(String(localized: "Edit Tracker URL…"), symbol: Symbol.pencil) { model.requestEditTracker(hash: id, rowIDs: ids) }
            menu.addAction(String(localized: "Remove Tracker"), symbol: Symbol.minusCircle) {
                model.perform { try $0.removeTrackers(hash: id, urls: urls) }
            }
            menu.addAction(String(localized: "Copy Tracker URL"), symbol: Symbol.docOnDoc) {
                model.copyToPasteboard(urls.joined(separator: "\n"))
            }
            // For trackers that reject the client ("not in the whitelist").
            let hosts = model.trackerHosts(urls)
            if !hosts.isEmpty, ExperimentalFeatures.trackerIdentities { addIdentityMenu(to: menu, hosts: hosts) }
        }
        if !messages.isEmpty {
            menu.addAction(String(localized: "Copy Error Message"), symbol: Symbol.exclamationmarkTriangle) {
                model.copyToPasteboard(messages.joined(separator: "\n"))
            }
        }
        if !urls.isEmpty, running {
            menu.addAction(String(localized: "Force Reannounce to Selected Trackers"), symbol: Symbol.arrowClockwise) {
                model.reannounce([id])
            }
        }
        if running {
            menu.addDivider()
            menu.addAction(String(localized: "Force Reannounce to All Trackers"), symbol: Symbol.arrowClockwiseCircle) {
                model.reannounce([id])
            }
        }
        return menu
    }

    /// "Identify As": which client the trackers on `hosts` are told this is, for all torrents.
    private func addIdentityMenu(to menu: NSMenu, hosts: [String]) {
        let model = model
        let rules = model.corePreferences.advanced.trackerIdentities
        let current = hosts.map { host in rules.first { $0.host.lowercased() == host }?.client }
        func state(_ client: SpoofedClient?) -> NSControl.StateValue {
            if current.allSatisfy({ $0 == client }) { return .on }
            return current.contains(client) ? .mixed : .off
        }
        menu.addSubmenu(String(localized: "Identify As"), symbol: Symbol.theatermasks) { sub in
            sub.addAction(String(localized: "qBit NeoRS"), state: state(nil)) { model.setTrackerIdentity(nil, hosts: hosts) }
            sub.addDivider()
            for client in SpoofedClient.all {
                let toolTip = String(localized: """
                    This tracker sees the peer ID and User-Agent of \(client.title), for all torrents. \
                    Many private trackers ban accounts for this.
                    """)
                sub.addAction(client.title, state: state(client), toolTip: toolTip) {
                    model.setTrackerIdentity(client, hosts: hosts)
                }
            }
        }
    }
}
