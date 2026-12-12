import SwiftUI

/// The Game Center status row in the grown-ups area.
///
/// Status is always visible. The explicit action is the only Game Center UI the
/// app presents: signed out, it offers the system sign-in; signed in, it opens
/// the achievements screen. There is no Game Center access point.
struct GameCenterRow: View {
    let isAuthenticated: Bool
    var onConnect: (() -> Void)?
    var onPresent: (() -> Void)?

    var body: some View {
        VStack(alignment: .leading, spacing: Theme.space3) {
            HStack(spacing: Theme.space3) {
                Image(systemName: isAuthenticated ? "trophy.fill" : "trophy")
                    .font(.system(size: 18, weight: .bold))
                    .foregroundStyle(isAuthenticated ? Theme.gold : Theme.inkSoft)
                    .frame(width: 44, height: 44)
                    .background(Theme.paper, in: Circle())

                VStack(alignment: .leading, spacing: 2) {
                    Text(L10n.string("gameCenter"))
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
            .frame(maxWidth: .infinity, minHeight: 44, alignment: .leading)
            .accessibilityElement(children: .ignore)
            .accessibilityIdentifier("settings.gameCenter")
            .accessibilityLabel(L10n.format("gameCenterStatus", status))

            if let action, let actionTitle, let actionIdentifier {
                Button(action: action) {
                    Text(actionTitle)
                        .font(.nunito(14, weight: .heavy))
                        .foregroundStyle(Theme.cream)
                        .padding(.horizontal, Theme.space4)
                        .frame(minHeight: 44)
                        .background(
                            Theme.ink,
                            in: Capsule(style: .continuous)
                        )
                }
                .buttonStyle(.plain)
                .accessibilityIdentifier(actionIdentifier)
                .accessibilityHint(hint)
                .frame(minHeight: 44)
            }
        }
        .padding(Theme.space3)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(Theme.paper, in: RoundedRectangle(cornerRadius: Theme.radiusSmall, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: Theme.radiusSmall, style: .continuous)
                .strokeBorder(Theme.border, lineWidth: 2)
        )
    }

    private var status: String {
        L10n.string(isAuthenticated ? "connected" : "notConnectedYet")
    }

    private var action: (() -> Void)? {
        isAuthenticated ? onPresent : onConnect
    }

    private var actionTitle: String? {
        L10n.string(isAuthenticated ? "achievements" : "connectGameCenter")
    }

    private var actionIdentifier: String? {
        guard action != nil else { return nil }
        return isAuthenticated
            ? "settings.gameCenter.achievements"
            : "settings.gameCenter.connect"
    }

    private var hint: String {
        L10n.string(
            isAuthenticated
                ? "gameCenterAchievementsHint"
                : "gameCenterConnectHint"
        )
    }
}
