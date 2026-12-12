import SwiftUI

/// One chapter of the album: emblem, ten sticker slots and the four chapter
/// badges. The spread is a full page in the album's pager, so it never scrolls
/// vertically on a phone.
struct AlbumSpread: View {
    @ObservedObject var model: AppModel
    let chapter: Int
    let stickerLevels: Set<Int>
    var onOpen: (Int) -> Void

    private static let symbols = [
        "house.fill",
        "carrot.fill",
        "building.2.fill",
        "leaf.fill",
        "globe.europe.africa.fill"
    ]

    private var levels: [Int] {
        guard let range = ProgressRules.levels(inChapter: chapter) else { return [] }
        return Array(range)
    }

    private var done: Int {
        levels.filter(stickerLevels.contains).count
    }

    private var badges: [Badge] {
        model.progress.badges(
            chapter: chapter,
            world: model.activeWorld,
            language: model.language
        )
    }

    var body: some View {
        VStack(alignment: .leading, spacing: Theme.space3) {
            header
            stickerGrid
            badgeList
        }
        .padding(Theme.space4)
        .background(
            Theme.paperDeep,
            in: RoundedRectangle(cornerRadius: Theme.radius, style: .continuous)
        )
        .overlay(
            RoundedRectangle(cornerRadius: Theme.radius, style: .continuous)
                .strokeBorder(Theme.border, lineWidth: 2)
        )
        .padding(.horizontal, 2)
        .padding(.vertical, Theme.space1)
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier("album.spread.\(chapter)")
    }

    // MARK: - Header

    private var header: some View {
        HStack(spacing: Theme.space3) {
            ZStack {
                Circle()
                    .fill(badges.contains(.star) ? Theme.gold : Theme.paper)
                Circle()
                    .strokeBorder(Theme.border, lineWidth: 2)

                Image(systemName: symbol)
                    .font(.system(size: 19, weight: .bold))
                    .foregroundStyle(Theme.ink)
            }
            .frame(width: 44, height: 44)
            .accessibilityHidden(true)

            VStack(alignment: .leading, spacing: 1) {
                Text(model.chapterName(chapter))
                    .font(.nunito(18, weight: .black))
                    .foregroundStyle(Theme.ink)
                    .lineLimit(1)
                    .minimumScaleFactor(0.75)

                Text(String(localized: "\(done) of 10 stickers"))
                    .font(.nunito(11, weight: .heavy))
                    .foregroundStyle(Theme.inkSoft)
                    .accessibilityIdentifier("album.spreadCount.\(chapter)")
            }

            Spacer(minLength: 0)
        }
    }

    // MARK: - Stickers

    private var stickerGrid: some View {
        VStack(spacing: 6) {
            ForEach(0..<2, id: \.self) { row in
                HStack(spacing: 6) {
                    ForEach(0..<5, id: \.self) { column in
                        let index = row * 5 + column
                        if levels.indices.contains(index) {
                            let level = levels[index]
                            let isFilled = stickerLevels.contains(level)
                            StickerSlot(
                                level: level,
                                theme: model.levelTheme(level),
                                url: isFilled ? stickerURL(level) : nil,
                                isFilled: isFilled,
                                onOpen: { onOpen(level) }
                            )
                        }
                    }
                }
            }
        }
        .accessibilityElement(children: .contain)
        .accessibilityLabel(String(localized: "Stickers for chapter \(chapter)"))
    }

    private func stickerURL(_ level: Int) -> URL? {
        guard let path = model.levelContent(level)?.sticker else { return nil }
        return model.assetURL(for: path)
    }

    // MARK: - Badges

    private var badgeList: some View {
        VStack(spacing: 0) {
            ForEach(Badge.order, id: \.self) { badge in
                let earned = badges.contains(badge)

                HStack(spacing: Theme.space2) {
                    ZStack {
                        Circle()
                            .fill(earned ? colour(for: badge) : Theme.paper)
                        Circle()
                            .strokeBorder(Theme.border, lineWidth: 2)

                        // A mark that is not colour alone: an earned badge keeps
                        // a small tick in every state and on every display.
                        if earned {
                            Image(systemName: "checkmark")
                                .font(.system(size: 9, weight: .black))
                                .foregroundStyle(
                                    badge == .firstTry || badge == .noHints
                                        ? Theme.cream
                                        : Theme.ink
                                )
                        }
                    }
                    .frame(width: 18, height: 18)

                    Text(badge.displayName)
                        .font(.nunito(11, weight: .heavy))
                        .foregroundStyle(earned ? Theme.ink : Theme.inkSoft)
                        .lineLimit(1)
                        .minimumScaleFactor(0.8)

                    Spacer(minLength: 4)

                    if !earned {
                        Text(String(localized: "not yet"))
                            .font(.nunito(9, weight: .bold))
                            .foregroundStyle(Theme.inkSoft)
                    }
                }
                .frame(minHeight: 24)
                .accessibilityElement(children: .ignore)
                .accessibilityIdentifier("album.badge.\(chapter).\(badge.rawValue)")
                .accessibilityLabel(
                    "\(badge.displayName), \(earned ? String(localized: "earned") : String(localized: "not yet"))"
                )
            }
        }
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier("album.badges.\(chapter)")
        .accessibilityLabel(String(localized: "Badges for chapter \(chapter)"))
    }

    private func colour(for badge: Badge) -> Color {
        switch badge {
        case .star: Theme.gold
        case .firstTry: Theme.sage
        case .noHints: Theme.berry
        case .helpFree: Theme.paperDeep
        }
    }

    private var symbol: String {
        Self.symbols.indices.contains(chapter - 1)
            ? Self.symbols[chapter - 1]
            : "book.fill"
    }
}
