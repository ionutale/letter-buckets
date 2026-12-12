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
                title: "Levels",
                detail: "Level \(level)",
                systemImage: "map",
                action: onLevels
            )
            item(
                id: "home.words",
                title: "Word Book",
                detail: "\(words) of \(wordsTotal) words",
                systemImage: "book.closed",
                action: onWords
            )
            item(
                id: "home.album",
                title: "Album",
                detail: "\(stickers) of \(stickersTotal) stickers",
                systemImage: "bookmark",
                action: onAlbum
            )
            item(
                id: "home.progress",
                title: "Progress",
                detail: "Accuracy \(accuracy)%",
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
        .accessibilityLabel("\(title), \(detail)")
    }
}
