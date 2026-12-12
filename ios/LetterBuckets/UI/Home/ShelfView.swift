import SwiftUI

/// The four destinations under the cover. Counts are the child's progress in
/// the active world and language; the buttons are large enough for a toddler
/// and each reads as one VoiceOver element.
struct ShelfView: View {
    let level: Int
    let words: Int
    let wordsTotal: Int
    let stickers: Int
    let stickersTotal: Int
    let accuracy: Int

    var onLevels: () -> Void
    var onWords: () -> Void
    var onAlbum: () -> Void
    var onProgress: () -> Void

    var body: some View {
        HStack(spacing: 0) {
            item(
                id: "home.levels",
                title: L10n.string("levels"),
                detail: L10n.format("level_number", level),
                systemImage: "map",
                action: onLevels
            )
            item(
                id: "home.words",
                title: L10n.string("word_book"),
                detail: L10n.format("wordsProgress", words, wordsTotal),
                systemImage: "book.closed",
                action: onWords
            )
            item(
                id: "home.album",
                title: L10n.string("album"),
                detail: L10n.format("stickersProgress", stickers, stickersTotal),
                systemImage: "bookmark",
                action: onAlbum
            )
            item(
                id: "home.progress",
                title: L10n.string("progress"),
                detail: L10n.format("accuracyDetail", accuracy),
                systemImage: "chart.bar",
                action: onProgress
            )
        }
        .frame(minHeight: 58)
        .background(
            Rectangle()
                .fill(Theme.border.opacity(0.7))
                .frame(height: 2)
                .frame(maxHeight: .infinity, alignment: .top)
        )
    }

    private func item(
        id: String,
        title: String,
        detail: String,
        systemImage: String,
        action: @escaping () -> Void
    ) -> some View {
        Button(action: action) {
            VStack(spacing: 2) {
                Image(systemName: systemImage)
                    .font(.system(size: 18, weight: .bold))
                    .foregroundStyle(Theme.inkSoft)
                Text(title)
                    .font(.nunito(11, weight: .heavy))
                    .foregroundStyle(Theme.ink)
                    .lineLimit(1)
                    .minimumScaleFactor(0.8)
                Text(detail)
                    .font(.nunito(9, weight: .semibold))
                    .foregroundStyle(Theme.inkSoft)
                    .lineLimit(1)
                    .minimumScaleFactor(0.75)
            }
            .frame(maxWidth: .infinity, minHeight: 56)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityIdentifier(id)
        .accessibilityLabel(L10n.format("labelValue", title, detail))
    }
}
