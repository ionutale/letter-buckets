import SwiftUI

/// The sticker album: a world chip, the sticker count, five paged chapter
/// spreads (ten stickers and four chapter badges each) and a dot pager.
///
/// A filled sticker is the level's shortcut and opens that level through the
/// same readiness gate as the map. An empty slot never opens anything; it only
/// names the level that will fill it. Art comes from the P1 bundle or a
/// downloaded P2/P3 pack and falls back to the slot number when a file is
/// missing, so a broken pack never leaves a blank tile.
struct AlbumView: View {
    @ObservedObject var model: AppModel

    @State private var activeChapter: Int?

    private let spreads = Array(1...ProgressRules.chapterCount)

    init(model: AppModel) {
        self.model = model
        _activeChapter = State(initialValue: model.currentChapter)
    }

    private var stickerLevels: Set<Int> {
        Set(ProgressRules.stickerLevels(clearedThrough: model.worldProgress.clearedThrough))
    }

    var body: some View {
        ZStack {
            Theme.paper.ignoresSafeArea()

            VStack(spacing: Theme.space3) {
                header
                    .padding(.top, Theme.space2)

                Text(L10n.format("stickersProgress", model.stickersUnlocked, model.stickersTotal))
                    .font(.nunito(14, weight: .bold))
                    .foregroundStyle(Theme.inkSoft)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .accessibilityIdentifier("album.count")

                ScrollViewReader { proxy in
                    // R54: the spread is a full page. Give every page the
                    // scroll view's exact height so its paper card reaches the
                    // pager instead of leaving an unfinished gap below the
                    // badges.
                    GeometryReader { geometry in
                        ScrollView(.horizontal, showsIndicators: false) {
                            HStack(spacing: 0) {
                                ForEach(spreads, id: \.self) { chapter in
                                    AlbumSpread(
                                        model: model,
                                        chapter: chapter,
                                        stickerLevels: stickerLevels,
                                        onOpen: { model.openLevel($0) }
                                    )
                                    .frame(
                                        width: geometry.size.width,
                                        height: geometry.size.height
                                    )
                                    .id(chapter)
                                }
                            }
                            .scrollTargetLayout()
                        }
                        .scrollTargetBehavior(.paging)
                        .scrollPosition(id: $activeChapter)
                        .task {
                            // The web opens the album at the child's current
                            // chapter. `scrollPosition` seeds from the first laid
                            // out page, so wait one layout pass before moving the
                            // pager and putting the active dot on that chapter.
                            activeChapter = model.currentChapter
                            try? await Task.sleep(nanoseconds: 100_000_000)
                            proxy.scrollTo(model.currentChapter, anchor: .center)
                            activeChapter = model.currentChapter
                        }
                    }

                    Spacer(minLength: Theme.space2)

                    pager(proxy)
                }
                .frame(maxWidth: 480)
            }
            .padding(.horizontal, Theme.space4)
            .padding(.bottom, Theme.space2)
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
        }
    }

    // MARK: - Header

    private var header: some View {
        HStack(spacing: Theme.space3) {
            BackButton(identifier: "album.back") { model.goBack() }

            Text(L10n.string("album"))
                .font(.nunito(24, weight: .black))
                .foregroundStyle(Theme.ink)
                .lineLimit(1)
                .minimumScaleFactor(0.7)
                .accessibilityAddTraits(.isHeader)

            Spacer(minLength: Theme.space2)

            Text(model.activeWorld.displayName)
                .font(.nunito(12, weight: .heavy))
                .foregroundStyle(Theme.inkSoft)
                .padding(.horizontal, Theme.space3)
                .frame(minHeight: 32)
                .background(Theme.paperDeep, in: Capsule())
                .overlay(Capsule().strokeBorder(Theme.border, lineWidth: 1))
                .accessibilityIdentifier("album.world")
                .accessibilityLabel(model.activeWorld.displayName)
        }
    }

    // MARK: - Pager

    private func pager(_ proxy: ScrollViewProxy) -> some View {
        HStack(spacing: 0) {
            ForEach(spreads, id: \.self) { chapter in
                Button {
                    activeChapter = chapter
                    proxy.scrollTo(chapter, anchor: .center)
                } label: {
                    Capsule()
                        .fill(activeChapter == chapter ? Theme.ochre : Theme.border)
                        .frame(width: activeChapter == chapter ? 18 : 8, height: 8)
                        .frame(width: 44, height: 44)
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityIdentifier("album.dot.\(chapter)")
                .accessibilityLabel(model.chapterName(chapter))
                .accessibilityValue(
                    activeChapter == chapter ? L10n.string("level_current") : ""
                )
                .accessibilityAddTraits(activeChapter == chapter ? [.isSelected] : [])
            }
        }
        .accessibilityElement(children: .contain)
        .accessibilityLabel(L10n.string("albumPages"))
    }
}
