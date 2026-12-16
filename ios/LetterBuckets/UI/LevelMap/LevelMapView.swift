import SwiftUI
import UIKit

/// The level map: back to home, five localized chapter tabs and the selected
/// chapter's 2×5 level grid.
///
/// A world that is not ready never reaches this screen. Play, the Levels shelf
/// and the level's back action all go through `AppModel.openLevelMap()`, which
/// opens the preparation card instead of a map over missing art. The map itself
/// never owns a download card: `RootView` presents it above every route.
struct LevelMapView: View {
    @ObservedObject var model: AppModel

    @State private var selectedChapter: Int
    @State private var toast: String?
    @State private var toastTask: Task<Void, Never>?

    init(model: AppModel) {
        self.model = model
        _selectedChapter = State(initialValue: model.currentChapter)
    }

    var body: some View {
        ZStack(alignment: .bottom) {
            Theme.paper.ignoresSafeArea()

            VStack(spacing: Theme.space3) {
                header
                    .padding(.top, Theme.space2)

                ChapterTabs(
                    world: model.activeWorld,
                    names: chapterNames,
                    stamps: model.chapterStamps,
                    selected: selectedChapter,
                    onSelect: { selectedChapter = $0 }
                )

                ScrollView(showsIndicators: false) {
                    LevelGrid(
                        levels: levels,
                        state: state(for:),
                        theme: { model.levelTheme($0) },
                        onSelect: open(_:)
                    )
                    .padding(.vertical, Theme.space1)
                }
            }
            .padding(.horizontal, Theme.space4)
            .padding(.bottom, Theme.space3)
            .frame(maxWidth: 560)

            if let toast {
                ToastView(message: toast, identifier: "map.toast")
                    .padding(.bottom, Theme.space6)
                    .transition(.opacity.combined(with: .move(edge: .bottom)))
            }
        }
        .onDisappear {
            toastTask?.cancel()
            toastTask = nil
        }
    }

    // MARK: - Header

    private var header: some View {
        HStack(spacing: Theme.space3) {
            Button(action: { model.goBack() }) {
                Image(systemName: "chevron.left")
                    .font(.system(size: 18, weight: .bold))
                    .foregroundStyle(Theme.ink)
                    .frame(width: 44, height: 44)
                    .background(Theme.paperDeep, in: Circle())
                    .overlay(Circle().strokeBorder(Theme.border, lineWidth: 2))
            }
            .buttonStyle(.plain)
            .accessibilityIdentifier("map.back")
            .accessibilityLabel(L10n.string("back"))

            Text(L10n.string("levels"))
                .font(.nunito(26, weight: .black))
                .foregroundStyle(Theme.ink)
                .accessibilityAddTraits(.isHeader)
                .lineLimit(1)
                .minimumScaleFactor(0.7)

            Spacer(minLength: Theme.space2)

            Text(model.activeWorld.displayName)
                .font(.nunito(12, weight: .heavy))
                .foregroundStyle(Theme.inkSoft)
                .padding(.horizontal, Theme.space3)
                .frame(minHeight: 32)
                .background(Theme.paperDeep, in: Capsule())
                .overlay(Capsule().strokeBorder(Theme.border, lineWidth: 1))
                .accessibilityHidden(true)
        }
    }

    // MARK: - Chapter and grid

    private var chapterNames: [String] {
        (1...ProgressRules.chapterCount).map { model.chapterName($0) }
    }

    private var levels: [Int] {
        guard let range = ProgressRules.levels(inChapter: selectedChapter) else { return [] }
        return Array(range)
    }

    private func state(for level: Int) -> LevelGrid.State {
        if model.isLevelDone(level) { return .done }
        if model.isLevelOpen(level) { return .current }
        return .locked
    }

    private func open(_ level: Int) {
        guard model.isLevelOpen(level) else {
            showLockedToast()
            return
        }
        model.openLevel(level)
    }

    /// The gentle locked-level hint. The level that unlocks any later level is
    /// the current one, not the tile that was tapped.
    private func showLockedToast() {
        toastTask?.cancel()

        let message = L10n.format("finish_level_first", model.currentLevel)
        withAnimation(.easeOut(duration: 0.16)) {
            toast = message
        }
        UIAccessibility.post(notification: .announcement, argument: message)

        toastTask = Task { @MainActor in
            try? await Task.sleep(nanoseconds: 3_000_000_000)
            guard !Task.isCancelled else { return }
            withAnimation(.easeIn(duration: 0.2)) {
                toast = nil
            }
            toastTask = nil
        }
    }
}
