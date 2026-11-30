import AppKit
import SwiftUI

/// Trackers (or web seeds) by host; clicking one copies its full address,
/// which may carry a private passkey and so is never shown in full.
struct TrackerList: View {
    let title: LocalizedStringKey
    let urls: [String]

    @State private var copied: String?

    var body: some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(title).font(.headline).padding(.bottom, 4)
            ForEach(urls, id: \.self) { url in
                Button {
                    copy(url)
                } label: {
                    row(url)
                }
                .buttonStyle(.plain)
                .help("Click to copy the full address")
            }
        }
    }

    private func row(_ url: String) -> some View {
        let parts = Self.parts(url)
        return HStack(spacing: 8) {
            Image(systemName: Symbol.globe)
                .foregroundStyle(.secondary)
                .accessibilityHidden(true)
            Text(verbatim: parts.host)
                .lineLimit(1)
                .truncationMode(.middle)
            Spacer(minLength: 12)
            if copied == url {
                Label("Copied", systemImage: Symbol.checkmark)
                    .foregroundStyle(.secondary)
                    .transition(.opacity)
            } else if let scheme = parts.scheme {
                Text(verbatim: scheme.uppercased())
                    .font(.caption.weight(.medium))
                    .foregroundStyle(.secondary)
            }
        }
        .frame(height: 24)
        .contentShape(.rect)
    }

    private func copy(_ url: String) {
        let board = NSPasteboard.general
        board.clearContents()
        board.setString(url, forType: .string)
        withAnimation(.easeOut(duration: 0.15)) { copied = url }
        Task {
            try? await Task.sleep(for: .seconds(1.5))
            if copied == url {
                withAnimation(.easeOut(duration: 0.3)) { copied = nil }
            }
        }
    }

    /// The host and scheme; the whole text when it isn't a URL.
    static func parts(_ url: String) -> (host: String, scheme: String?) {
        guard let components = URLComponents(string: url), let host = components.host, !host.isEmpty else {
            return (url, nil)
        }
        return (host, components.scheme)
    }
}
