import SwiftUI

/// Temporary destination for routes whose real screen arrives in a later task.
struct PlaceholderScreen: View {
    let title: String
    let message: String
    var onBack: () -> Void

    var body: some View {
        ZStack {
            Theme.paper.ignoresSafeArea()

            VStack(spacing: Theme.space4) {
                Text(title)
                    .font(.nunito(36, weight: .black))
                    .foregroundStyle(Theme.ink)
                    .accessibilityAddTraits(.isHeader)

                Text(message)
                    .font(.nunito(16, weight: .semibold))
                    .foregroundStyle(Theme.inkSoft)
                    .multilineTextAlignment(.center)

                Button(action: onBack) {
                    HStack(spacing: Theme.space2) {
                        Image(systemName: "chevron.left")
                        Text(L10n.string("back"))
                    }
                    .font(.nunito(18, weight: .bold))
                    .foregroundStyle(Theme.cream)
                    .padding(.horizontal, Theme.space5)
                    .frame(minHeight: 48)
                    .background(Theme.sage, in: Capsule())
                }
                .buttonStyle(.plain)
                .accessibilityIdentifier("placeholder.back")
                .padding(.top, Theme.space3)
            }
            .padding(Theme.space5)
            .frame(maxWidth: 420)
        }
    }
}
