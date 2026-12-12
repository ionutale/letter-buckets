import SwiftUI

/// The three-second reset. A press-and-hold fills the capsule with berry ink and
/// only fires the action once the hold completes.
///
/// `LongPressGesture` owns the cancellation rules: a short tap, a drag past
/// `maximumDistance`, a stolen scroll or an interruption calls `pressing(false)`
/// and stops the timer. A raw drag only reports `onEnded`, which is why the old
/// version could keep filling after the finger left the capsule.
struct ResetHoldButton: View {
    let action: () -> Void

    @State private var isPressing = false
    @State private var didComplete = false
    @State private var progress: Double = 0
    @State private var holdStartedAt: Date?
    @State private var holdTask: Task<Void, Never>?

    private let holdDuration: TimeInterval = 3
    /// The capsule is 56 pt tall, so leaving it vertically is a 28 pt move.
    /// A 24 pt allowance cancels before the finger can slip off the end.
    private let maximumDistance: CGFloat = 24

    private var percent: Int {
        Int((min(max(progress, 0), 1) * 100).rounded())
    }

    var body: some View {
        ZStack(alignment: .leading) {
            Capsule()
                .fill(Theme.paper)

            GeometryReader { proxy in
                Capsule()
                    .fill(Theme.berry.opacity(0.32))
                    .frame(width: proxy.size.width * progress)
            }

            HStack(spacing: Theme.space2) {
                Image(systemName: progress >= 1 ? "checkmark.circle.fill" : "arrow.counterclockwise")
                    .font(.system(size: 17, weight: .bold))

                Text(progress >= 1 ? L10n.string("progressReset") : L10n.string("hold_to_reset"))
                    .font(.nunito(16, weight: .heavy))

                Spacer(minLength: Theme.space2)

                Text(L10n.format("percent", percent))
                    .font(.nunito(12, weight: .heavy))
                    .monospacedDigit()
                    .opacity(isPressing || progress > 0 ? 1 : 0)
            }
            .foregroundStyle(Theme.ink)
            .padding(.horizontal, Theme.space4)
        }
        .frame(minHeight: 56)
        .overlay(
            Capsule().strokeBorder(Theme.berry.opacity(0.45), lineWidth: 2)
        )
        .contentShape(Capsule())
        .onLongPressGesture(
            minimumDuration: holdDuration,
            maximumDistance: maximumDistance,
            pressing: { pressing in
                if pressing {
                    beginHold()
                } else {
                    endHold()
                }
            },
            perform: { completeHold() }
        )
        .onDisappear { cancelHold() }
        .accessibilityElement(children: .ignore)
        .accessibilityIdentifier("settings.reset")
        .accessibilityAddTraits(.isButton)
        .accessibilityLabel(L10n.string("reset_progress"))
        .accessibilityValue(L10n.format("percentSpoken", percent))
        .accessibilityHint(L10n.string("holdThreeSeconds"))
    }

    private func beginHold() {
        guard !isPressing else { return }
        isPressing = true
        didComplete = false
        progress = 0

        let started = Date()
        holdStartedAt = started
        holdTask?.cancel()
        holdTask = Task { @MainActor in
            while !Task.isCancelled {
                try? await Task.sleep(nanoseconds: 50_000_000)
                guard !Task.isCancelled, isPressing, !didComplete else { return }

                let elapsed = Date().timeIntervalSince(started) / holdDuration
                progress = min(1, elapsed)

                if progress >= 1 {
                    // The long-press callback should fire at the same moment;
                    // this is the timer's fallback so a completed hold always
                    // resets even if the gesture's perform is delayed.
                    completeHold()
                    return
                }
            }
        }
    }

    /// `pressing(false)` can arrive just before `perform` when the long press
    /// succeeds, so a release after the full duration completes rather than
    /// cancels. A release before it — including a short tap — cancels.
    private func endHold() {
        guard !didComplete else { return }
        if let started = holdStartedAt, Date().timeIntervalSince(started) >= holdDuration {
            completeHold()
        } else {
            cancelHold()
        }
    }

    private func completeHold() {
        guard isPressing, !didComplete else { return }
        didComplete = true
        isPressing = false
        progress = 1
        holdStartedAt = nil
        holdTask?.cancel()
        holdTask = nil
        action()
    }

    private func cancelHold() {
        guard !didComplete else { return }
        isPressing = false
        holdStartedAt = nil
        holdTask?.cancel()
        holdTask = nil
        progress = 0
    }
}
