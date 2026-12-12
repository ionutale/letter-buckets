import SwiftUI

/// One hidden letter position in the word row.
///
/// Empty slots are dashed and tappable; a filled slot locks and speaks the
/// placed letter. A hint or a wrong-word suggestion draws a gold ring and adds
/// the spoken “Hint” value, so the nudge is never colour-only.
struct SlotView: View {
    let index: Int
    /// The placed letter, or `nil` while the slot is empty.
    let letter: String?
    /// The whole word's length, for “Empty slot 2 of 4”.
    let totalLetters: Int
    let isPulsing: Bool
    let isSuggested: Bool
    var onTap: () -> Void

    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    private var filled: Bool { letter != nil }
    private var highlighted: Bool { isPulsing || isSuggested }

    var body: some View {
        Button(action: onTap) {
            ZStack {
                RoundedRectangle(cornerRadius: Theme.radiusSmall, style: .continuous)
                    .fill(filled ? Theme.paperDeep : Theme.paperDeep.opacity(0.55))

                if filled {
                    RoundedRectangle(cornerRadius: Theme.radiusSmall, style: .continuous)
                        .strokeBorder(Theme.border, lineWidth: 2)

                    Text(letter ?? "")
                        .font(.nunito(28, weight: .black))
                        .foregroundStyle(Theme.ink)
                        .minimumScaleFactor(0.5)
                        .lineLimit(1)
                } else {
                    RoundedRectangle(cornerRadius: Theme.radiusSmall, style: .continuous)
                        .strokeBorder(
                            highlighted ? Theme.ochre : Theme.inkSoft.opacity(0.45),
                            style: StrokeStyle(lineWidth: highlighted ? 3 : 2, dash: [6, 4])
                        )
                }
            }
            .aspectRatio(1, contentMode: .fit)
            .scaleEffect(filled && !reduceMotion ? 1 : 0.97)
            .animation(
                reduceMotion ? nil : .spring(response: 0.3, dampingFraction: 0.62),
                value: filled
            )
            .overlay {
                if highlighted {
                    RoundedRectangle(cornerRadius: Theme.radiusSmall, style: .continuous)
                        .strokeBorder(Theme.gold, lineWidth: 3)
                        .scaleEffect(reduceMotion ? 1 : (isPulsing ? 1.08 : 1))
                        .opacity(isPulsing && !reduceMotion ? 0.9 : 1)
                        .animation(
                            reduceMotion
                                ? nil
                                : .easeInOut(duration: 0.45).repeatCount(5, autoreverses: true),
                            value: isPulsing
                        )
                }
            }
            .shadow(
                color: Theme.ink.opacity(highlighted ? 0.16 : 0.08),
                radius: highlighted ? 6 : 2,
                x: 0,
                y: highlighted ? 4 : 2
            )
        }
        .buttonStyle(.plain)
        .disabled(filled)
        .accessibilityIdentifier("wordPanel.slot.\(index)")
        .accessibilityLabel(accessibilityLabel)
        .accessibilityValue(highlighted ? String(localized: "Hint") : "")
    }

    private var accessibilityLabel: String {
        if let letter, !letter.isEmpty {
            return String(localized: "Letter \(letter)")
        }
        return String(localized: "Empty slot \(index + 1) of \(totalLetters)")
    }
}
