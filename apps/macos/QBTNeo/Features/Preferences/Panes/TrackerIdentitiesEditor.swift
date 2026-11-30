import SwiftUI

/// Settings › Privacy: tracker hosts told another client's identity
/// (`advanced.tracker_identities`; also set from the Trackers tab's "Identify As").
struct TrackerIdentitiesEditor: View {
    @Binding var rules: [TrackerIdentityRule]

    var body: some View {
        VStack(alignment: .leading, spacing: Design.Spacing.small) {
            Text(SettingsCatalog.title("tracker_identities"))
            ForEach(rules.indices, id: \.self) { index in
                HStack(spacing: Design.Spacing.regular) {
                    TextField(String(localized: "Tracker host"), text: host(index), prompt: Text(verbatim: "tracker.example.org"))
                        .frame(minWidth: 200)
                    Picker(String(localized: "Client"), selection: $rules[index].client) {
                        ForEach(SpoofedClient.all, id: \.self) { Text($0.title).tag($0) }
                    }
                    .labelsHidden()
                    .fixedSize()
                    Button(String(localized: "Remove"), systemImage: Symbol.minusCircle) { rules.remove(at: index) }
                        .labelStyle(.iconOnly)
                        .buttonStyle(.borderless)
                }
            }
            Button(String(localized: "Add Tracker"), systemImage: Symbol.plus) {
                rules.append(TrackerIdentityRule(host: "", client: .qBittorrent))
            }
        }
    }

    /// Host names compare lower-case, without spaces.
    private func host(_ index: Int) -> Binding<String> {
        Binding {
            rules.indices.contains(index) ? rules[index].host : ""
        } set: {
            if rules.indices.contains(index) { rules[index].host = $0.trimmingCharacters(in: .whitespaces).lowercased() }
        }
    }
}
