import SwiftUI

/// The chapter badges this completion just earned, in `Badge.order`.
///
/// Badges are derived from level marks, never stored, so this row is only the
/// difference between the chapter's badges when the level opened and now. The
/// colour sets are the web album's: gold star, sage first try, berry no hints
/// and a paper chip for never needing help.
struct BadgeRow: View {
    let badges: [Badge]

    var body: some View {
        HStack(spacing: Theme.space2) {
            ForEach(badges, id: \.self) { badge in
                Text(badge.displayName)
                    .font(.nunito(13, weight: .heavy))
                    .foregroundStyle(badge.foreground)
                    .padding(.horizontal, Theme.space3)
                    .frame(minHeight: 32)
                    .background(badge.background, in: Capsule())
                    .overlay(
                        Capsule().strokeBorder(
                            badge.usesBorder ? Theme.border : Color.clear,
                            lineWidth: 2
                        )
                    )
                    .accessibilityIdentifier("complete.badge.\(badge.rawValue)")
            }
        }
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier("complete.badges")
        .accessibilityLabel(L10n.string("badges_new"))
    }
}

extension Badge {
    var displayName: String {
        switch self {
        case .star: L10n.string("badge_star")
        case .firstTry: L10n.string("badge_firsttry")
        case .noHints: L10n.string("badge_nohints")
        case .helpFree: L10n.string("badge_helpfree")
        }
    }

    /// One colour source for the completion chips and the album checklist.
    var background: Color {
        switch self {
        case .star: Theme.gold
        case .firstTry: Theme.sage
        case .noHints: Theme.berry
        case .helpFree: Theme.paperDeep
        }
    }

    var foreground: Color {
        switch self {
        case .star, .helpFree: Theme.ink
        case .firstTry, .noHints: Theme.cream
        }
    }

    var usesBorder: Bool {
        switch self {
        case .star, .helpFree: true
        case .firstTry, .noHints: false
        }
    }
}
