import SwiftUI

/// A paper-ink coach mark. Step 1 explains the buckets on the level screen;
/// step 2 explains the two input paths inside the word panel. “How to play” in
/// Settings (Task 15) resets the stored flag so both appear again.
///
/// The view is reusable on purpose: it has no session or route knowledge, only
/// a step and a dismissal action.
struct CoachMarkView: View {
    /// 1 (bucket cue) or 2 (tile and slot cue).
    let step: Int
    var onDismiss: () -> Void

    var body: some View {
        HStack(spacing: Theme.space3) {
            Image(systemName: "lightbulb.fill")
                .font(.system(size: 18, weight: .bold))
                .foregroundStyle(Theme.gold)
                .accessibilityHidden(true)

            Text(message)
                .font(.nunito(14, weight: .bold))
                .foregroundStyle(Theme.cream)
                .fixedSize(horizontal: false, vertical: true)

            Button(action: onDismiss) {
                Text(String(localized: "Got it"))
                    .font(.nunito(14, weight: .heavy))
                    .foregroundStyle(Theme.ink)
                    .padding(.horizontal, Theme.space3)
                    .frame(minHeight: 44)
                    .background(Theme.gold, in: Capsule())
            }
            .buttonStyle(.plain)
            .accessibilityIdentifier("coach.gotIt")
        }
        .padding(Theme.space3)
        .background(Theme.ink, in: RoundedRectangle(cornerRadius: Theme.radius, style: .continuous))
        .shadow(color: Theme.ink.opacity(0.28), radius: 8, x: 0, y: 4)
        .frame(maxWidth: 440)
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier("coach")
        .accessibilityLabel(message)
    }

    private var message: String {
        switch step {
        case 1: String(localized: "Tap a bucket")
        default: String(localized: "Drag the letter to the gap, or tap it, then tap the gap.")
        }
    }
}
