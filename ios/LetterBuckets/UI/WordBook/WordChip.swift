import SwiftUI

/// One chip in the Word Book.
///
/// Unlocked: the clue thumbnail, the word and a speaker, with the whole chip as
/// the speaker button. Locked: a question mark that never reveals the word. The
/// chip reads as one VoiceOver element in both states.
struct WordChip: View {
    let word: String
    let level: Int
    let wordIndex: Int
    let clueURL: URL?
    let isUnlocked: Bool
    var onSpeak: () -> Void

    var body: some View {
        if isUnlocked {
            Button(action: onSpeak) {
                HStack(spacing: 4) {
                    thumbnail

                    Text(word)
                        .font(.nunito(13, weight: .heavy))
                        .tracking(0.04 * 13)
                        .foregroundStyle(Theme.ink)
                        .lineLimit(1)
                        .minimumScaleFactor(0.5)
                        .layoutPriority(1)

                    Image(systemName: "speaker.wave.2.fill")
                        .font(.system(size: 9, weight: .bold))
                        .foregroundStyle(Theme.inkSoft.opacity(0.8))
                }
                .padding(.horizontal, 6)
                .frame(maxWidth: .infinity, minHeight: 44)
                .background(
                    Theme.paper,
                    in: RoundedRectangle(cornerRadius: Theme.radiusSmall, style: .continuous)
                )
                .overlay(
                    RoundedRectangle(cornerRadius: Theme.radiusSmall, style: .continuous)
                        .strokeBorder(Theme.border, lineWidth: 2)
                )
            }
            .buttonStyle(.plain)
            .accessibilityIdentifier("wordBook.word.\(level).\(wordIndex)")
            .accessibilityLabel(String(localized: "Hear \(word)"))
            .accessibilityHint(String(localized: "Plays the word"))
        } else {
            Text("?")
                .font(.nunito(18, weight: .black))
                .foregroundStyle(Theme.inkSoft)
                .frame(maxWidth: .infinity, minHeight: 44)
                .background(
                    Theme.paperDeep.opacity(0.55),
                    in: RoundedRectangle(cornerRadius: Theme.radiusSmall, style: .continuous)
                )
                .overlay(
                    RoundedRectangle(cornerRadius: Theme.radiusSmall, style: .continuous)
                        .strokeBorder(
                            Theme.inkSoft.opacity(0.25),
                            style: StrokeStyle(lineWidth: 2, dash: [4, 3])
                        )
                )
                .accessibilityElement(children: .ignore)
                .accessibilityIdentifier("wordBook.locked.\(level).\(wordIndex)")
                .accessibilityLabel(String(localized: "Word locked, level \(level)"))
        }
    }

    private var thumbnail: some View {
        ZStack {
            Theme.paperDeep
            ArtworkImage(url: clueURL)
        }
        .frame(width: 22, height: 22)
        .clipShape(RoundedRectangle(cornerRadius: 6, style: .continuous))
        .accessibilityHidden(true)
    }
}
