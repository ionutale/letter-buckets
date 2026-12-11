import SwiftUI

/// Minimal home for the Task 4 scaffold. Task 10 replaces it with the paper-cut
/// cover, world switcher, shelf and download card.
struct HomeView: View {
    var onPlay: () -> Void
    var onSettings: () -> Void

    var body: some View {
        ZStack {
            Theme.paper.ignoresSafeArea()

            VStack(spacing: Theme.space5) {
                Spacer(minLength: Theme.space6)

                VStack(spacing: Theme.space4) {
                    LetterTiles()

                    VStack(spacing: Theme.space2) {
                        Text("Letter Buckets")
                            .font(.nunito(46, weight: .black))
                            .foregroundStyle(Theme.ink)
                            .lineLimit(1)
                            .minimumScaleFactor(0.55)
                            .accessibilityAddTraits(.isHeader)

                        Text("Sort the letters. Fill the buckets.")
                            .font(.nunito(16, weight: .semibold))
                            .foregroundStyle(Theme.inkSoft)
                    }
                    .multilineTextAlignment(.center)
                }

                Spacer()

                Button(action: onPlay) {
                    HStack(spacing: Theme.space3) {
                        Image(systemName: "play.fill")
                        Text("Play")
                    }
                    .font(.nunito(24, weight: .black))
                    .foregroundStyle(Theme.cream)
                    .frame(maxWidth: 280, minHeight: 56)
                    .background(Theme.ochre, in: Capsule())
                    .overlay(Capsule().strokeBorder(Theme.ink.opacity(0.15), lineWidth: 2))
                    .shadow(color: Theme.ink.opacity(0.18), radius: 0, x: 0, y: 4)
                }
                .buttonStyle(.plain)
                .accessibilityIdentifier("home.play")

                Button(action: onSettings) {
                    Image(systemName: "gearshape.fill")
                        .font(.system(size: 21, weight: .bold))
                        .foregroundStyle(Theme.inkSoft)
                        .frame(width: 48, height: 48)
                        .background(Theme.cream, in: Circle())
                        .overlay(Circle().strokeBorder(Theme.border, lineWidth: 2))
                }
                .buttonStyle(.plain)
                .accessibilityLabel("Settings")
                .accessibilityIdentifier("home.settings")

                Spacer(minLength: Theme.space5)
            }
            .padding(Theme.space5)
        }
    }
}

/// A small letter-tile flourish: the buckets waiting to be filled.
private struct LetterTiles: View {
    private let tiles: [(letter: String, color: Color)] = [
        ("A", Theme.sage),
        ("B", Theme.ochre),
        ("C", Theme.berry),
    ]

    var body: some View {
        HStack(spacing: Theme.space3) {
            ForEach(Array(tiles.enumerated()), id: \.offset) { index, tile in
                Text(tile.letter)
                    .font(.nunito(26, weight: .black))
                    .foregroundStyle(Theme.cream)
                    .frame(width: 52, height: 58)
                    .background(tile.color, in: RoundedRectangle(cornerRadius: Theme.radiusSmall))
                    .overlay(
                        RoundedRectangle(cornerRadius: Theme.radiusSmall)
                            .strokeBorder(Theme.ink.opacity(0.12), lineWidth: 2)
                    )
                    .rotationEffect(.degrees(index == 1 ? 0 : index == 0 ? -4 : 4))
            }
        }
        .accessibilityHidden(true)
    }
}
