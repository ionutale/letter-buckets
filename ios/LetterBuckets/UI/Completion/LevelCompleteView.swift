import SwiftUI
import UIKit

/// The level-complete card: shown above the level once the third word's panel
/// closes. It names the level (or “You did it!” after world 3), stamps a
/// finished chapter, reveals the sticker, lists the badges this level earned
/// and lets the child hear the three solved words again.
///
/// It is deliberately driven by `AppModel.levelComplete`, which only a fresh
/// third-word completion fills; a level restored with its words already done
/// never presents it (R38).
struct LevelCompleteView: View {
    @ObservedObject var model: AppModel
    let state: LevelCompleteState

    @State private var announced = false
    @AccessibilityFocusState private var headingFocused: Bool

    var body: some View {
        ZStack {
            Theme.paper.ignoresSafeArea()

            CelebrationView()

            ScrollView {
                VStack(spacing: Theme.space4) {
                    title

                    if let stamp = state.stamp {
                        ChapterStampView(chapter: stamp)
                    }

                    if let path = state.stickerPath {
                        StickerView(
                            url: model.assetURL(for: path, world: state.world)
                        )
                    }

                    if !state.badges.isEmpty {
                        BadgeRow(badges: state.badges)
                    }

                    words

                    actions
                }
                .padding(.horizontal, Theme.space4)
                .padding(.vertical, Theme.space5)
                .frame(maxWidth: 480)
                .frame(maxWidth: .infinity)
            }
        }
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier("complete")
        .accessibilityLabel(titleText)
        .onAppear(perform: announce)
    }

    // MARK: - Title

    private var titleText: String {
        state.isFinal
            ? String(localized: "You did it!")
            : String(localized: "Level complete!")
    }

    private var title: some View {
        VStack(spacing: Theme.space1) {
            Text(titleText)
                .font(.nunito(30, weight: .black))
                .foregroundStyle(Theme.ink)
                .multilineTextAlignment(.center)
                .accessibilityAddTraits(.isHeader)
                .accessibilityFocused($headingFocused)

            Text(String(localized: "Level \(state.level)"))
                .font(.nunito(14, weight: .heavy))
                .foregroundStyle(Theme.inkSoft)
        }
    }

    // MARK: - Words

    private var words: some View {
        VStack(spacing: Theme.space2) {
            ForEach(Array(state.words.enumerated()), id: \.offset) { index, word in
                WordCompleteCard(word: word, index: index) {
                    model.hearCompletedWord(index, of: state)
                }
            }
        }
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier("complete.words")
        .accessibilityLabel(String(localized: "The words you made"))
    }

    // MARK: - Actions

    private var primaryTitle: String {
        if state.isFinal {
            return String(localized: "Word Book")
        }
        return state.level >= ProgressRules.maxLevel
            ? String(localized: "Next world")
            : String(localized: "Next level")
    }

    private var actions: some View {
        VStack(spacing: Theme.space3) {
            Button(action: { model.advanceLevelComplete() }) {
                Text(primaryTitle)
                    .font(.nunito(20, weight: .black))
                    .foregroundStyle(Theme.cream)
                    .frame(maxWidth: 320, minHeight: 54)
                    .background(Theme.ochre, in: Capsule())
                    .overlay(Capsule().strokeBorder(Theme.ink.opacity(0.15), lineWidth: 2))
            }
            .buttonStyle(.plain)
            .accessibilityIdentifier("complete.next")

            Button(action: { model.dismissLevelComplete() }) {
                Text(String(localized: "Back to levels"))
                    .font(.nunito(17, weight: .heavy))
                    .foregroundStyle(Theme.ink)
                    .frame(maxWidth: 320, minHeight: 48)
                    .background(Theme.paperDeep, in: Capsule())
                    .overlay(Capsule().strokeBorder(Theme.border, lineWidth: 2))
            }
            .buttonStyle(.plain)
            .accessibilityIdentifier("complete.back")
        }
        .padding(.top, Theme.space2)
    }

    // MARK: - Announce

    private func announce() {
        guard !announced else { return }
        announced = true
        // Move VoiceOver into the card; the route behind it is hidden from
        // accessibility in RootView for as long as the card is up.
        headingFocused = true
        UIAccessibility.post(notification: .announcement, argument: titleText)
    }
}

/// A chapter stamp. It lands with a small overshoot unless Reduce Motion is on.
private struct ChapterStampView: View {
    let chapter: Int

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var landed = false

    var body: some View {
        HStack(spacing: Theme.space2) {
            Image(systemName: "star.fill")
                .font(.system(size: 18, weight: .bold))

            Text(String(localized: "Chapter \(chapter)"))
                .font(.nunito(17, weight: .black))
                .kerning(0.6)
        }
        .foregroundStyle(Theme.ink)
        .padding(.horizontal, Theme.space4)
        .frame(minHeight: 40)
        .background(Theme.gold, in: Capsule())
        .overlay(Capsule().strokeBorder(Theme.ink.opacity(0.12), lineWidth: 2))
        .scaleEffect(landed ? 1 : 0.6)
        .rotationEffect(.degrees(landed ? -3 : -12))
        .opacity(landed ? 1 : 0)
        .animation(
            reduceMotion
                ? nil
                : .spring(response: 0.45, dampingFraction: 0.55).delay(0.15),
            value: landed
        )
        .onAppear { landed = true }
        .accessibilityElement(children: .ignore)
        .accessibilityIdentifier("complete.stamp")
        .accessibilityLabel(String(localized: "Chapter \(chapter) stamp"))
    }
}
