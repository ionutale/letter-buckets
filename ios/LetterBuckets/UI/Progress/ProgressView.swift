import SwiftUI

/// The grown-ups progress view: words completed, first try, with mistakes,
/// correct and wrong letters, accuracy and one card per chapter.
///
/// It reads the save for the active world and language and has no analytics,
/// network call or score: a local snapshot of what the child has played. A
/// fresh save shows the empty state instead of zero-valued cards.
struct ProgressScreenView: View {
    @ObservedObject var model: AppModel

    private var metrics: Metrics { model.worldProgress.metrics }
    private var attempts: Int { metrics.correctPlacements + metrics.wrongPlacements }
    private var hasProgress: Bool { metrics.wordsCompleted > 0 || attempts > 0 }

    private let columns = [
        GridItem(.flexible(), spacing: Theme.space3),
        GridItem(.flexible(), spacing: Theme.space3)
    ]

    private let statColumns = [
        GridItem(.flexible(), alignment: .leading),
        GridItem(.flexible(), alignment: .leading)
    ]

    var body: some View {
        ZStack {
            Theme.paper.ignoresSafeArea()

            VStack(spacing: Theme.space2) {
                header
                    .padding(.top, Theme.space2)

                ScrollView(showsIndicators: false) {
                    Group {
                        if hasProgress {
                            content
                        } else {
                            emptyState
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
            BackButton(identifier: "progress.back") { model.goBack() }

            Text(String(localized: "Progress"))
                .font(.nunito(24, weight: .black))
                .foregroundStyle(Theme.ink)
                .lineLimit(1)
                .minimumScaleFactor(0.8)
                .accessibilityAddTraits(.isHeader)

            Spacer(minLength: Theme.space2)

            Text(model.activeWorld.displayName)
                .font(.nunito(12, weight: .heavy))
                .foregroundStyle(Theme.inkSoft)
                .padding(.horizontal, Theme.space3)
                .frame(minHeight: 32)
                .background(Theme.paperDeep, in: Capsule())
                .overlay(Capsule().strokeBorder(Theme.border, lineWidth: 1))
                .accessibilityIdentifier("progress.world")
                .accessibilityLabel(model.activeWorld.displayName)
        }
    }

    // MARK: - Content

    private var content: some View {
        VStack(alignment: .leading, spacing: Theme.space4) {
            LazyVGrid(columns: columns, spacing: Theme.space3) {
                MetricCard(
                    value: "\(metrics.wordsCompleted)",
                    title: String(localized: "Words completed"),
                    identifier: "progress.words"
                )
                MetricCard(
                    value: "\(metrics.wordsFirstTry)",
                    title: String(localized: "First try"),
                    identifier: "progress.firstTry"
                )
                MetricCard(
                    value: "\(metrics.wordsWithMistakes)",
                    title: String(localized: "With mistakes"),
                    identifier: "progress.mistakes"
                )
                MetricCard(
                    value: "\(model.accuracy)%",
                    title: String(localized: "Accuracy"),
                    accent: true,
                    identifier: "progress.accuracy"
                )
            }

            HStack(spacing: Theme.space3) {
                letterStat(
                    title: String(localized: "Correct letters"),
                    value: metrics.correctPlacements,
                    identifier: "progress.correctLetters"
                )
                letterStat(
                    title: String(localized: "Wrong letters"),
                    value: metrics.wrongPlacements,
                    identifier: "progress.wrongLetters"
                )
            }

            chapters
        }
    }

    private func letterStat(title: String, value: Int, identifier: String) -> some View {
        HStack(spacing: Theme.space2) {
            Text(title)
                .font(.nunito(12, weight: .bold))
                .foregroundStyle(Theme.inkSoft)
                .lineLimit(2)
                .minimumScaleFactor(0.8)

            Spacer(minLength: 4)

            Text("\(value)")
                .font(.nunito(20, weight: .black))
                .monospacedDigit()
                .foregroundStyle(Theme.ink)
        }
        .padding(Theme.space3)
        .frame(maxWidth: .infinity, minHeight: 56)
        .background(
            Theme.paperDeep,
            in: RoundedRectangle(cornerRadius: Theme.radiusSmall, style: .continuous)
        )
        .overlay(
            RoundedRectangle(cornerRadius: Theme.radiusSmall, style: .continuous)
                .strokeBorder(Theme.border, lineWidth: 2)
        )
        .accessibilityElement(children: .ignore)
        .accessibilityIdentifier(identifier)
        .accessibilityLabel("\(title), \(value)")
    }

    private var chapters: some View {
        VStack(alignment: .leading, spacing: Theme.space2) {
            Text(String(localized: "By chapter"))
                .font(.nunito(17, weight: .heavy))
                .foregroundStyle(Theme.ink)
                .accessibilityAddTraits(.isHeader)

            ForEach(1...ProgressRules.chapterCount, id: \.self) { chapter in
                chapterCard(chapter)
            }
        }
    }

    private func chapterCard(_ chapter: Int) -> some View {
        let stats = metrics.chapter(chapter)
        let chapterAttempts = stats.correctPlacements + stats.wrongPlacements

        return VStack(alignment: .leading, spacing: Theme.space2) {
            HStack(spacing: Theme.space2) {
                Text(model.chapterName(chapter))
                    .font(.nunito(14, weight: .heavy))
                    .foregroundStyle(Theme.ink)
                    .lineLimit(1)
                    .minimumScaleFactor(0.8)

                Spacer(minLength: 4)

                Text(chapterAttempts > 0 ? "\(chapterAccuracy(stats))%" : "—")
                    .font(.nunito(18, weight: .black))
                    .monospacedDigit()
                    .foregroundStyle(Theme.ink)
                    .accessibilityIdentifier("progress.chapter.\(chapter).accuracy")
            }

            LazyVGrid(columns: statColumns, alignment: .leading, spacing: 2) {
                chapterStat(String(localized: "Words completed"), stats.wordsCompleted)
                chapterStat(String(localized: "First try"), stats.wordsFirstTry)
                chapterStat(String(localized: "With mistakes"), stats.wordsWithMistakes)
                chapterStat(String(localized: "Correct letters"), stats.correctPlacements)
                chapterStat(String(localized: "Wrong letters"), stats.wrongPlacements)
            }
        }
        .padding(Theme.space3)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(
            Theme.paperDeep,
            in: RoundedRectangle(cornerRadius: Theme.radiusSmall, style: .continuous)
        )
        .overlay(
            RoundedRectangle(cornerRadius: Theme.radiusSmall, style: .continuous)
                .strokeBorder(Theme.border, lineWidth: 2)
        )
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier("progress.chapter.\(chapter)")
    }

    private func chapterStat(_ title: String, _ value: Int) -> some View {
        HStack(spacing: 4) {
            Text(title)
                .foregroundStyle(Theme.inkSoft)
            Text("\(value)")
                .foregroundStyle(Theme.ink)
                .monospacedDigit()
        }
        .font(.nunito(11, weight: .semibold))
        .lineLimit(1)
        .minimumScaleFactor(0.7)
    }

    private func chapterAccuracy(_ stats: ChapterMetrics) -> Int {
        let total = stats.correctPlacements + stats.wrongPlacements
        guard total > 0 else { return 0 }
        return Int((Double(stats.correctPlacements) / Double(total) * 100).rounded())
    }

    // MARK: - Empty state

    private var emptyState: some View {
        VStack(spacing: Theme.space3) {
            Image(systemName: "chart.bar")
                .font(.system(size: 34, weight: .bold))
                .foregroundStyle(Theme.inkSoft.opacity(0.7))

            Text("No words completed yet.")
                .font(.nunito(17, weight: .bold))
                .foregroundStyle(Theme.inkSoft)
                .multilineTextAlignment(.center)
                .accessibilityIdentifier("progress.empty")
        }
        .frame(maxWidth: .infinity)
        .padding(Theme.space5)
        .background(
            Theme.paperDeep,
            in: RoundedRectangle(cornerRadius: Theme.radius, style: .continuous)
        )
        .overlay(
            RoundedRectangle(cornerRadius: Theme.radius, style: .continuous)
                .strokeBorder(Theme.border, lineWidth: 2)
        )
    }
}
