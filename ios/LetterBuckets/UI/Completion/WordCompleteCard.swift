import SwiftUI

/// One solved word on the completion card. The whole card is the speaker
/// button, matching the web's word-plus-speaker row: a child can tap the word
/// to hear it again without aiming at a small icon.
struct WordCompleteCard: View {
    let word: String
    let index: Int
    var onSpeak: () -> Void

    var body: some View {
        Button(action: onSpeak) {
            HStack(spacing: Theme.space1) {
                Text(word)
                    .font(.nunito(18, weight: .black))
                    .kerning(1.2)
                    .lineLimit(1)
                    .minimumScaleFactor(0.7)

                Image(systemName: "speaker.wave.2.fill")
                    .font(.system(size: 13, weight: .bold))
                    .opacity(0.65)
            }
            .foregroundStyle(Theme.ink)
            .padding(.horizontal, Theme.space4)
            .frame(minHeight: 44)
            .background(
                Theme.paperDeep,
                in: RoundedRectangle(cornerRadius: Theme.radiusSmall, style: .continuous)
            )
            .overlay(
                RoundedRectangle(cornerRadius: Theme.radiusSmall, style: .continuous)
                    .strokeBorder(Theme.border, lineWidth: 2)
            )
        }
        .buttonStyle(.plain)
        .accessibilityIdentifier("complete.word.\(index)")
        .accessibilityLabel(word)
        .accessibilityHint(String(localized: "Hear the word"))
    }
}
