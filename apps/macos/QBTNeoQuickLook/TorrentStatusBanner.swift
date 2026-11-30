import SwiftUI

/// "Already in qBit NeoRS": the state as on the cards (symbol, word and
/// progress bar in the state color), with the percent and size.
struct TorrentStatusBanner: View {
    let status: QuickLookTorrentStatus

    @Environment(\.colorScheme) private var colorScheme

    private var tint: Color {
        let rgb = colorScheme == .dark ? status.darkColor : status.lightColor
        guard rgb.count == 3 else { return .secondary }
        return Color(.sRGB, red: rgb[0], green: rgb[1], blue: rgb[2])
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack(alignment: .firstTextBaseline, spacing: 8) {
                Image(systemName: status.symbol)
                    .foregroundStyle(tint)
                    .accessibilityHidden(true)
                Text(verbatim: status.status)
                    .font(.system(.body, design: .rounded, weight: .bold))
                    .foregroundStyle(tint)
                    .lineLimit(2)
                Spacer(minLength: 12)
                Text("Already in qBit NeoRS")
                    .font(.callout)
                    .foregroundStyle(.secondary)
            }
            // Drawn like the cards' bar: system progress bars turn gray in
            // Quick Look's inactive panel.
            Capsule()
                .fill(.quaternary)
                .overlay(alignment: .leading) {
                    GeometryReader { proxy in
                        Capsule()
                            .fill(tint)
                            .frame(width: proxy.size.width * min(max(status.progress, 0), 1))
                    }
                }
                .frame(height: 6)
            HStack {
                Text(status.progress.formatted(.percent.precision(.fractionLength(0...1))))
                Spacer()
                Text(verbatim: status.sizeText)
            }
            .font(.callout)
            .foregroundStyle(.secondary)
            .monospacedDigit()
        }
        .padding(12)
        .background(.quaternary.opacity(0.6), in: .rect(cornerRadius: 10))
        .accessibilityElement(children: .combine)
    }
}
