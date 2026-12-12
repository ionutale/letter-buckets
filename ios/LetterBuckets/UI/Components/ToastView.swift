import SwiftUI

/// A short, calm message that floats above a screen and never blocks it.
///
/// The caller owns when it appears and disappears; the map shows it for a
/// locked level. The identifier is passed in so a screen can give its own toast
/// a stable accessibility id and a UI test can assert it.
struct ToastView: View {
    let message: String
    var identifier: String = "toast"

    var body: some View {
        Text(message)
            .font(.nunito(15, weight: .bold))
            .foregroundStyle(Theme.cream)
            .multilineTextAlignment(.center)
            .padding(.horizontal, Theme.space4)
            .padding(.vertical, Theme.space3)
            .background(Theme.ink.opacity(0.92), in: Capsule())
            .shadow(color: Theme.ink.opacity(0.22), radius: 10, x: 0, y: 4)
            .accessibilityIdentifier(identifier)
            .accessibilityLabel(message)
            .allowsHitTesting(false)
    }
}
