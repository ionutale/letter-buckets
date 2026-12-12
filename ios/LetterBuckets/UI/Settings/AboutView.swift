import SwiftUI

/// About, in the app. No link leaves the game: the notes, credits and the
/// Romanian Gemini voice attribution are plain text.
struct AboutView: View {
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        ZStack {
            Theme.paper.ignoresSafeArea()

            VStack(spacing: Theme.space2) {
                header
                    .padding(.top, Theme.space2)

                ScrollView(showsIndicators: false) {
                    Text(bodyText)
                        .font(.nunito(15, weight: .semibold))
                        .foregroundStyle(Theme.inkSoft)
                        .lineSpacing(5)
                        .fixedSize(horizontal: false, vertical: true)
                        .accessibilityIdentifier("about.body")
                        .padding(.vertical, Theme.space2)
                        .frame(maxWidth: 480)
                        .frame(maxWidth: .infinity, alignment: .leading)
                }
            }
            .padding(.horizontal, Theme.space4)
            .padding(.bottom, Theme.space2)
        }
    }

    private var header: some View {
        HStack(spacing: Theme.space3) {
            BackButton(identifier: "about.back") { dismiss() }

            Text(L10n.string("about"))
                .font(.nunito(24, weight: .black))
                .foregroundStyle(Theme.ink)
                .accessibilityAddTraits(.isHeader)
                .accessibilityIdentifier("about.title")

            Spacer(minLength: Theme.space2)
        }
    }

    private var bodyText: String {
        (1...7)
            .map { L10n.string("aboutBody\($0)") }
            .joined(separator: "\n\n")
    }
}
