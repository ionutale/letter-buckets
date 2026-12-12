import SwiftUI

/// One level: back to the map, the level number and theme, the done count, mute,
/// the 16:9 plate and the three buckets. “Play again” appears once all three
/// buckets are done.
///
/// The session belongs to `AppModel` and is non-nil exactly while this screen is
/// on the route; `AppModel` clears it on every way out. A bucket tap opens the
/// word panel carrier (Task 12) and plays the word's voice.
struct LevelView: View {
    @ObservedObject var model: AppModel
    let level: Int

    @AccessibilityFocusState private var focusedBucket: Int?

    private var session: LevelSession? { model.session }
    private var content: LevelContent? { model.levelContent(level) }

    private var doneCount: Int {
        session?.buckets.filter { $0.status == .done }.count ?? 0
    }

    private var isComplete: Bool { session?.isLevelComplete == true }

    private var showsCoach: Bool {
        level == 1 && !model.isCoachStepDone(.bucket) && !isComplete && model.wordPanel == nil
    }

    private let bucketColors: [Color] = [Theme.sage, Theme.ochre, Theme.berry]

    var body: some View {
        ZStack(alignment: .bottom) {
            Theme.paper.ignoresSafeArea()

            VStack(spacing: Theme.space4) {
                header

                plate

                buckets

                if isComplete {
                    playAgainButton
                }

                Spacer(minLength: 0)
            }
            .padding(.horizontal, Theme.space4)
            .padding(.top, Theme.space2)
            .padding(.bottom, Theme.space4)
            .frame(maxWidth: 480)

            if showsCoach {
                CoachMarkView(step: 1, onDismiss: { model.dismissCoach(.bucket) })
                    .padding(.horizontal, Theme.space4)
                    .padding(.bottom, Theme.space4)
            }
        }
        .onChange(of: model.wordPanel) { oldValue, newValue in
            // Task 12 traps focus in the panel cover; when the cover closes,
            // put VoiceOver back on the bucket that was opened. A completion
            // card takes focus instead, so never pull it behind the overlay.
            guard let oldValue, newValue == nil else { return }
            guard !model.isCompletionPresentedOrPending else { return }
            focusedBucket = oldValue.wordIndex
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
            .accessibilityIdentifier("level.back")
            .accessibilityLabel(L10n.string("back"))

            VStack(alignment: .leading, spacing: 0) {
                Text(L10n.format("level_number", level))
                    .font(.nunito(12, weight: .heavy))
                    .foregroundStyle(Theme.inkSoft)

                Text(content?.theme ?? "")
                    .font(.nunito(24, weight: .black))
                    .foregroundStyle(Theme.ink)
                    .lineLimit(1)
                    .minimumScaleFactor(0.7)
                    .accessibilityIdentifier("level.theme")
            }

            Spacer(minLength: Theme.space2)

            Text(L10n.format("levelDoneCountShort", doneCount))
                .font(.nunito(15, weight: .heavy))
                .monospacedDigit()
                .foregroundStyle(Theme.inkSoft)
                .padding(.horizontal, Theme.space3)
                .frame(minHeight: 36)
                .background(Theme.paperDeep, in: Capsule())
                .overlay(Capsule().strokeBorder(Theme.border, lineWidth: 2))
                .accessibilityIdentifier("level.doneCount")
                .accessibilityLabel(L10n.format("levelDoneCount", doneCount))

            Button(action: { model.setMuted(!model.isMuted) }) {
                Image(systemName: model.isMuted ? "speaker.slash.fill" : "speaker.wave.2.fill")
                    .font(.system(size: 16, weight: .bold))
                    .foregroundStyle(Theme.inkSoft)
                    .frame(width: 44, height: 44)
                    .background(Theme.paperDeep, in: Circle())
                    .overlay(Circle().strokeBorder(Theme.border, lineWidth: 2))
            }
            .buttonStyle(.plain)
            .accessibilityIdentifier("level.mute")
            .accessibilityLabel(L10n.string("sound"))
            .accessibilityValue(L10n.string(model.isMuted ? "off" : "on"))
        }
    }

    // MARK: - Plate

    private var plate: some View {
        ZStack {
            Theme.paperDeep

            if let path = content?.plate {
                ArtworkImage(url: model.assetURL(for: path), maxPixelSize: 1200)
            }
        }
        .aspectRatio(16.0 / 9.0, contentMode: .fit)
        .frame(maxWidth: .infinity)
        .clipShape(RoundedRectangle(cornerRadius: Theme.radius, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: Theme.radius, style: .continuous)
                .strokeBorder(Theme.border, lineWidth: 2)
        )
        .shadow(color: Theme.ink.opacity(0.10), radius: 6, x: 0, y: 3)
        .accessibilityElement(children: .ignore)
        .accessibilityIdentifier("level.plate")
        .accessibilityLabel(L10n.string("levelPicture"))
    }

    // MARK: - Buckets

    private var buckets: some View {
        HStack(alignment: .top, spacing: Theme.space3) {
            ForEach(0..<ProgressRules.wordsPerLevel, id: \.self) { index in
                BucketView(
                    number: index + 1,
                    status: bucket(index).status,
                    clueURL: clueURL(index),
                    word: bucket(index).word,
                    color: bucketColors.indices.contains(index) ? bucketColors[index] : Theme.sage,
                    onTap: { model.openBucket(index) }
                )
                .accessibilityFocused($focusedBucket, equals: index)
            }
        }
        .accessibilityElement(children: .contain)
        .accessibilityLabel(L10n.string("words"))
    }

    private func bucket(_ index: Int) -> Bucket {
        if let session, session.buckets.indices.contains(index) {
            return session.buckets[index]
        }
        return Bucket(index: index, status: .closed, word: nil)
    }

    private func clueURL(_ index: Int) -> URL? {
        guard let words = content?.words, words.indices.contains(index) else { return nil }
        return model.assetURL(for: words[index].clue)
    }

    // MARK: - Play again

    private var playAgainButton: some View {
        Button(action: { model.playAgain() }) {
            Text(L10n.string("playAgain"))
                .font(.nunito(19, weight: .black))
                .foregroundStyle(Theme.cream)
                .frame(maxWidth: 320, minHeight: 52)
                .background(Theme.ochre, in: Capsule())
                .overlay(Capsule().strokeBorder(Theme.ink.opacity(0.15), lineWidth: 2))
        }
        .buttonStyle(.plain)
        .accessibilityIdentifier("level.playAgain")
    }
}
