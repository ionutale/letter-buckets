import SwiftUI

/// The three-second reset. A press-and-hold fills the capsule with berry ink and
/// only fires the action once the hold completes; lifting or dragging away
/// cancels it. The gesture works with a touch, a stylus and XCUITest's
/// `press(forDuration:)`.
struct ResetHoldButton: View {
    let action: () -> Void

    @State private var isPressing = false
    @State private var progress: Double = 0
    @State private var holdTask: Task<Void, Never>?

    private let holdDuration: TimeInterval = 3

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

                Text(progress >= 1 ? "Progress reset" : "Hold to reset")
                    .font(.nunito(16, weight: .heavy))

                Spacer(minLength: Theme.space2)

                Text("\(percent)%")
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
        .gesture(
            DragGesture(minimumDistance: 0)
                .onChanged { _ in beginHold() }
                .onEnded { _ in cancelHold() }
        )
        .onDisappear { cancelHold() }
        .accessibilityElement(children: .ignore)
        .accessibilityIdentifier("settings.reset")
        .accessibilityAddTraits(.isButton)
        .accessibilityLabel("Reset progress")
        .accessibilityValue("\(percent) percent")
        .accessibilityHint("Hold for three seconds.")
    }

    private func beginHold() {
        guard !isPressing else { return }
        isPressing = true
        progress = 0

        let started = Date()
        holdTask?.cancel()
        holdTask = Task { @MainActor in
            while !Task.isCancelled {
                try? await Task.sleep(nanoseconds: 50_000_000)
                guard !Task.isCancelled, isPressing else { return }

                let elapsed = Date().timeIntervalSince(started) / holdDuration
                progress = min(1, elapsed)

                if progress >= 1 {
                    isPressing = false
                    holdTask = nil
                    action()
                    return
                }
            }
        }
    }

    private func cancelHold() {
        isPressing = false
        holdTask?.cancel()
        holdTask = nil
        if progress < 1 {
            progress = 0
        }
    }
}
