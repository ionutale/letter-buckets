import SwiftUI

/// The Word Book: every word in the active world and language, grouped into the
/// five chapters.
///
/// A chip is unlocked once its word has ever been completed; an unlocked chip
/// shows the clue, the word and a speaker that replays the clip. A locked chip
/// stays a question mark. The count is the save's permanent unlocked words, so
/// it follows the home's world switch and language choice.
struct WordBookView: View {
    @ObservedObject var model: AppModel

    private var progress: WorldProgress { model.worldProgress }

    var body: some View {
        ZStack {
            Theme.paper.ignoresSafeArea()

            VStack(spacing: Theme.space2) {
                header
                    .padding(.top, Theme.space2)

                ScrollView(showsIndicators: false) {
                    VStack(alignment: .leading, spacing: Theme.space4) {
                        ForEach(1...ProgressRules.chapterCount, id: \.self) { chapter in
                            chapterSection(chapter)
                        }
                    }
                    .padding(.vertical, Theme.space2)
                    .frame(maxWidth: 480)
                    .frame(maxWidth: .infinity)
                }
            }
            .padding(.horizontal, Theme.space4)
            .padding(.bottom, Theme.space2)
        }
    }

    // MARK: - Header

    private var header: some View {
        HStack(spacing: Theme.space3) {
            BackButton(identifier: "wordBook.back") { model.goBack() }

            VStack(alignment: .leading, spacing: 0) {
                Text(L10n.string("word_book"))
                    .font(.nunito(24, weight: .black))
                    .foregroundStyle(Theme.ink)
                    .lineLimit(1)
                    .minimumScaleFactor(0.7)
                    .accessibilityAddTraits(.isHeader)

                Text(L10n.format("wordsProgress", model.wordsUnlocked, model.wordsTotal))
                    .font(.nunito(13, weight: .bold))
                    .foregroundStyle(Theme.inkSoft)
                    .accessibilityIdentifier("wordBook.count")
            }

            Spacer(minLength: Theme.space2)

            Text(model.activeWorld.displayName)
                .font(.nunito(12, weight: .heavy))
                .foregroundStyle(Theme.inkSoft)
                .padding(.horizontal, Theme.space3)
                .frame(minHeight: 32)
                .background(Theme.paperDeep, in: Capsule())
                .overlay(Capsule().strokeBorder(Theme.border, lineWidth: 1))
                .accessibilityIdentifier("wordBook.world")
                .accessibilityLabel(model.activeWorld.displayName)
        }
    }

    // MARK: - Chapters

    private func chapterSection(_ chapter: Int) -> some View {
        VStack(alignment: .leading, spacing: Theme.space1) {
            HStack(spacing: Theme.space2) {
                Text(model.chapterName(chapter))
                    .font(.nunito(17, weight: .heavy))
                    .foregroundStyle(Theme.ink)
                    .accessibilityAddTraits(.isHeader)
                    .lineLimit(2)
                    .minimumScaleFactor(0.8)

                if model.chapterStamps.contains(chapter) {
                    Image(systemName: "star.fill")
                        .font(.system(size: 12, weight: .bold))
                        .foregroundStyle(Theme.gold)
                        .accessibilityHidden(true)
                }

                Spacer(minLength: 0)
            }
            .padding(.bottom, 2)

            ForEach(levels(in: chapter), id: \.self) { level in
                levelRow(level)
            }
        }
    }

    private func levelRow(_ level: Int) -> some View {
        HStack(spacing: Theme.space2) {
            Text("\(level)")
                .font(.nunito(12, weight: .heavy))
                .monospacedDigit()
                .foregroundStyle(Theme.inkSoft)
                .frame(width: 24, alignment: .trailing)
                .accessibilityHidden(true)

            ForEach(0..<ProgressRules.wordsPerLevel, id: \.self) { wordIndex in
                chip(level: level, wordIndex: wordIndex)
            }

            Spacer(minLength: 0)
        }
        .frame(minHeight: 48)
    }

    @ViewBuilder
    private func chip(level: Int, wordIndex: Int) -> some View {
        if let word = model.levelContent(level)?.words[safe: wordIndex] {
            let isUnlocked = progress.unlocked[
                ProgressRules.wordKey(level: level, wordIndex: wordIndex)
            ] == true

            WordChip(
                word: word.word,
                level: level,
                wordIndex: wordIndex,
                clueURL: isUnlocked ? model.assetURL(for: word.clue) : nil,
                isUnlocked: isUnlocked,
                onSpeak: { model.hearWord(level: level, wordIndex: wordIndex) }
            )
        }
    }

    private func levels(in chapter: Int) -> [Int] {
        guard let range = ProgressRules.levels(inChapter: chapter) else { return [] }
        return Array(range)
    }
}

private extension Array {
    subscript(safe index: Int) -> Element? {
        indices.contains(index) ? self[index] : nil
    }
}
