import SwiftUI

/// A calm, in-app “How to play” sheet that works on every save.
///
/// The interactive coach marks still appear on level 1 (and after a reset); this
/// sheet is the grown-ups shortcut for a child who is past level 1 and wants the
/// two rules again. It never routes the player into a level.
struct HowToPlayView: View {
    @Environment(\.dismiss) private var dismiss

    private let tips: [(systemImage: String, text: String)] = [
        ("hand.point.up.left.fill", L10n.string("coach_bucket")),
        ("hand.draw.fill", L10n.string("coach_tile"))
    ]

    var body: some View {
        ZStack {
            Theme.paper.ignoresSafeArea()

            VStack(spacing: Theme.space2) {
                header
                    .padding(.top, Theme.space2)

                ScrollView(showsIndicators: false) {
                    VStack(alignment: .leading, spacing: Theme.space3) {
                        ForEach(Array(tips.enumerated()), id: \.offset) { index, tip in
                            tipCard(number: index + 1, tip: tip)
                        }
                    }
                    .padding(.vertical, Theme.space2)
                    .frame(maxWidth: 480)
                    .frame(maxWidth: .infinity)
                }
            }
            .padding(.horizontal, Theme.space4)
            .padding(.bottom, Theme.space2)
        }
    }

    private var header: some View {
        HStack(spacing: Theme.space3) {
            BackButton(identifier: "howToPlay.back") { dismiss() }

            Text(L10n.string("how_to_play"))
                .font(.nunito(24, weight: .black))
                .foregroundStyle(Theme.ink)
                .lineLimit(1)
                .minimumScaleFactor(0.7)
                .accessibilityAddTraits(.isHeader)
                .accessibilityIdentifier("howToPlay.title")

            Spacer(minLength: Theme.space2)
        }
    }

    private func tipCard(
        number: Int,
        tip: (systemImage: String, text: String)
    ) -> some View {
        HStack(alignment: .top, spacing: Theme.space3) {
            ZStack {
                Circle().fill(Theme.gold)
                Text("\(number)")
                    .font(.nunito(17, weight: .black))
                    .foregroundStyle(Theme.ink)
            }
            .frame(width: 44, height: 44)
            .accessibilityHidden(true)

            HStack(alignment: .top, spacing: Theme.space2) {
                Image(systemName: tip.systemImage)
                    .font(.system(size: 18, weight: .bold))
                    .foregroundStyle(Theme.ochre)
                    .accessibilityHidden(true)

                Text(tip.text)
                    .font(.nunito(16, weight: .semibold))
                    .foregroundStyle(Theme.ink)
                    .fixedSize(horizontal: false, vertical: true)
            }

            Spacer(minLength: 0)
        }
        .padding(Theme.space4)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(
            Theme.paperDeep,
            in: RoundedRectangle(cornerRadius: Theme.radius, style: .continuous)
        )
        .overlay(
            RoundedRectangle(cornerRadius: Theme.radius, style: .continuous)
                .strokeBorder(Theme.border, lineWidth: 2)
        )
        .accessibilityElement(children: .combine)
    }
}
