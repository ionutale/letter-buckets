import SwiftUI

/// The home: paper cover, the current level's Play action, chapter stars, mode
/// chip, three-world switcher and the four-destination shelf.
///
/// The download preparation card is an overlay owned by `AppModel`: tapping an
/// unlocked world whose pack is missing opens it, and closing it returns to the
/// cover. A clean save never shows it and never starts a download.
struct HomeView: View {
    @ObservedObject var model: AppModel

    var body: some View {
        ZStack {
            Theme.paper.ignoresSafeArea()

            VStack(spacing: Theme.space2) {
                header
                    .padding(.top, Theme.space2)

                GeometryReader { proxy in
                    ScrollView(showsIndicators: false) {
                        VStack(spacing: Theme.space3) {
                            CoverView(
                                clueURLs: model.coverClueURLs,
                                level: model.currentLevel,
                                theme: model.currentTheme,
                                onPlay: { model.play() }
                            )

                            statusLine
                                .padding(.top, Theme.space1)

                            WorldSwitcher(
                                activeWorld: model.activeWorld,
                                availability: { model.availability(of: $0) },
                                onSelect: { model.openWorld($0) }
                            )
                        }
                        .padding(.vertical, Theme.space2)
                        .frame(maxWidth: 420)
                        .frame(
                            maxWidth: .infinity,
                            minHeight: proxy.size.height,
                            alignment: .center
                        )
                    }
                }

                ShelfView(
                    level: model.currentLevel,
                    words: model.wordsUnlocked,
                    wordsTotal: model.wordsTotal,
                    stickers: model.stickersUnlocked,
                    stickersTotal: model.stickersTotal,
                    accuracy: model.accuracy,
                    onLevels: { model.openLevelMap() },
                    onWords: { model.openWordBook() },
                    onAlbum: { model.openAlbum() },
                    onProgress: { model.openProgress() }
                )
            }
            .padding(.horizontal, Theme.space4)
            .padding(.bottom, Theme.space2)

            if let world = model.downloadCardWorld {
                downloadOverlay(for: world)
            }
        }
    }

    // MARK: - Header

    private var header: some View {
        HStack(spacing: Theme.space2) {
            Text("Letter Buckets")
                .font(.nunito(20, weight: .black))
                .foregroundStyle(Theme.inkSoft)
                .lineLimit(1)
                .minimumScaleFactor(0.8)
                .accessibilityAddTraits(.isHeader)

            Spacer(minLength: Theme.space2)

            Button(action: { model.openSettings() }) {
                Text(model.language.rawValue.uppercased())
                    .font(.nunito(13, weight: .heavy))
                    .foregroundStyle(Theme.ink)
                    .tracking(0.08 * 13)
                    .padding(.horizontal, Theme.space3)
                    .frame(minWidth: 48, minHeight: 44)
                    .background(Theme.paperDeep, in: Capsule())
                    .overlay(Capsule().strokeBorder(Theme.border, lineWidth: 2))
            }
            .buttonStyle(.plain)
            .accessibilityIdentifier("home.language")
            .accessibilityLabel("Language, \(model.language.nativeName)")

            Button(action: { model.openSettings() }) {
                Image(systemName: "gearshape.fill")
                    .font(.system(size: 19, weight: .bold))
                    .foregroundStyle(Theme.inkSoft)
                    .frame(width: 44, height: 44)
                    .background(Theme.paperDeep, in: Circle())
                    .overlay(Circle().strokeBorder(Theme.border, lineWidth: 2))
            }
            .buttonStyle(.plain)
            .accessibilityIdentifier("home.settings")
            .accessibilityLabel("Settings")
        }
    }

    // MARK: - Status

    private var statusLine: some View {
        HStack(spacing: Theme.space2) {
            HStack(spacing: 2) {
                ForEach(1...ProgressRules.chapterCount, id: \.self) { stamp in
                    Image(systemName: model.chapterStamps.contains(stamp) ? "star.fill" : "star")
                        .font(.system(size: 14, weight: .bold))
                        .foregroundStyle(
                            model.chapterStamps.contains(stamp) ? Theme.gold : Theme.border
                        )
                }
            }
            .accessibilityElement(children: .ignore)
            .accessibilityLabel(
                "Chapter stamps, \(model.chapterStamps.count) of \(ProgressRules.chapterCount)"
            )

            Text("Chapter \(model.currentChapter)")
                .font(.nunito(12, weight: .bold))
                .foregroundStyle(Theme.inkSoft)

            Text(modeTitle)
                .font(.nunito(12, weight: .heavy))
                .foregroundStyle(Theme.inkSoft)
                .padding(.horizontal, 9)
                .padding(.vertical, 3)
                .background(Theme.paperDeep, in: Capsule())
                .overlay(Capsule().strokeBorder(Theme.border, lineWidth: 1))
        }
        .frame(minHeight: 32)
    }

    private var modeTitle: String {
        switch model.mode {
        case .easy: "Easy"
        case .medium: "Medium"
        case .hard: "Hard"
        }
    }

    // MARK: - Download card

    private func downloadOverlay(for world: WorldID) -> some View {
        ZStack {
            Color.black.opacity(0.28)
                .ignoresSafeArea()
                .onTapGesture { model.closeDownloadCard() }
                .accessibilityHidden(true)

            DownloadCard(
                world: world,
                availability: model.availability(of: world),
                onPrimary: {
                    Task { await model.ensureWorldReady(world) }
                },
                onOpen: { model.openWorld(world) },
                onDownloadAll: { model.openSettings() },
                onClose: { model.closeDownloadCard() }
            )
            .padding(Theme.space5)
        }
        .transition(.opacity)
    }
}
