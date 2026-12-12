import SwiftUI

/// The Game Center status row. Task 16 replaces the placeholder service behind
/// `GameCenterProviding`; Settings only reads the authentication state, so the
/// row starts honest and needs no UI change when the real service lands.
struct GameCenterRow: View {
    let isAuthenticated: Bool

    var body: some View {
        HStack(spacing: Theme.space3) {
            Image(systemName: isAuthenticated ? "trophy.fill" : "trophy")
                .font(.system(size: 18, weight: .bold))
                .foregroundStyle(isAuthenticated ? Theme.gold : Theme.inkSoft)
                .frame(width: 44, height: 44)
                .background(Theme.paper, in: Circle())

            VStack(alignment: .leading, spacing: 2) {
                Text("Game Center")
                    .font(.nunito(16, weight: .heavy))
                    .foregroundStyle(Theme.ink)

                Text(status)
                    .font(.nunito(12, weight: .semibold))
                    .foregroundStyle(Theme.inkSoft)
            }

            Spacer(minLength: Theme.space2)

            Circle()
                .fill(isAuthenticated ? Theme.sage : Theme.border)
                .frame(width: 10, height: 10)
                .accessibilityHidden(true)
        }
        .padding(Theme.space3)
        .frame(maxWidth: .infinity, minHeight: 56, alignment: .leading)
        .background(Theme.paper, in: RoundedRectangle(cornerRadius: Theme.radiusSmall, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: Theme.radiusSmall, style: .continuous)
                .strokeBorder(Theme.border, lineWidth: 2)
        )
        .accessibilityElement(children: .ignore)
        .accessibilityIdentifier("settings.gameCenter")
        .accessibilityLabel("Game Center, \(status)")
    }

    private var status: String {
        isAuthenticated ? "Connected" : "Not connected yet"
    }
}
