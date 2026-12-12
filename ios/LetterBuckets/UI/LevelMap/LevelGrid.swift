import SwiftUI

/// The ten level tiles of one chapter, two columns by five rows.
///
/// Each tile is done, current or locked. The state is not carried by colour
/// alone: a gold star marks a done level, the current level shows a "Now" badge
/// and an ochre ring, and a locked level shows a padlock. VoiceOver hears the
/// same state through the tile's value.
struct LevelGrid: View {
    enum State: String {
        case done
        case current
        case locked

        var title: String {
            switch self {
            case .done: L10n.string("level_done")
            case .current: L10n.string("level_current")
            case .locked: L10n.string("level_locked")
            }
        }
    }

    let levels: [Int]
    let state: (Int) -> State
    let theme: (Int) -> String
    var onSelect: (Int) -> Void

    private let columns = [
        GridItem(.flexible(), spacing: Theme.space3),
        GridItem(.flexible(), spacing: Theme.space3)
    ]

    var body: some View {
        LazyVGrid(columns: columns, spacing: Theme.space3) {
            ForEach(levels, id: \.self) { level in
                tile(level)
            }
        }
    }

    private func tile(_ level: Int) -> some View {
        let state = state(level)

        return Button {
            onSelect(level)
        } label: {
            ZStack(alignment: .topTrailing) {
                VStack(spacing: 2) {
                    Text("\(level)")
                        .font(.nunito(24, weight: .black))
                        .foregroundStyle(state == .locked ? Theme.inkSoft : Theme.ink)

                    Text(theme(level))
                        .font(.nunito(11, weight: .semibold))
                        .foregroundStyle(Theme.inkSoft)
                        .multilineTextAlignment(.center)
                        .lineLimit(2)
                        .minimumScaleFactor(0.8)
                }
                .frame(maxWidth: .infinity, minHeight: 88)
                .padding(.horizontal, Theme.space2)
                .background(background(for: state), in: RoundedRectangle(cornerRadius: Theme.radius, style: .continuous))
                .overlay(
                    RoundedRectangle(cornerRadius: Theme.radius, style: .continuous)
                        .strokeBorder(border(for: state), lineWidth: state == .current ? 3 : 2)
                )

                mark(for: state)
                    .padding(7)
            }
        }
        .buttonStyle(.plain)
        .accessibilityIdentifier("map.level.\(level)")
        .accessibilityLabel(L10n.format("levelNamed", level, theme(level)))
        .accessibilityValue(state.title)
    }

    private func background(for state: State) -> Color {
        switch state {
        case .done: Theme.sage.opacity(0.16)
        case .current: Theme.paper
        case .locked: Theme.paperDeep.opacity(0.7)
        }
    }

    private func border(for state: State) -> Color {
        switch state {
        case .done: Theme.sage.opacity(0.5)
        case .current: Theme.ochre
        case .locked: Theme.border
        }
    }

    @ViewBuilder
    private func mark(for state: State) -> some View {
        switch state {
        case .done:
            Image(systemName: "star.fill")
                .font(.system(size: 13, weight: .bold))
                .foregroundStyle(Theme.gold)
                .accessibilityHidden(true)
        case .current:
            Text(L10n.string("level_current"))
                .font(.nunito(9, weight: .heavy))
                .foregroundStyle(Theme.cream)
                .padding(.horizontal, 7)
                .padding(.vertical, 3)
                .background(Theme.ochre, in: Capsule())
                .accessibilityHidden(true)
        case .locked:
            Image(systemName: "lock.fill")
                .font(.system(size: 12, weight: .bold))
                .foregroundStyle(Theme.inkSoft.opacity(0.55))
                .accessibilityHidden(true)
        }
    }
}
