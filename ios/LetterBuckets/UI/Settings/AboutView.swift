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

            Text("About")
                .font(.nunito(24, weight: .black))
                .foregroundStyle(Theme.ink)
                .accessibilityAddTraits(.isHeader)
                .accessibilityIdentifier("about.title")

            Spacer(minLength: Theme.space2)
        }
    }

    private var bodyText: String {
        [
            String(
                localized: "Letter Buckets is a calm, offline word game for children aged 4–8, in Romanian, Italian, English, German and Russian."
            ),
            String(localized: "Made by AIU Media."),
            String(localized: "Version 1.0."),
            String(
                localized: "150 levels in three worlds. World 1 ships with the app; worlds 2 and 3 are downloaded by a grown-up when the family is ready."
            ),
            String(
                localized: "Nunito is bundled under the SIL Open Font License. Illustrations were generated locally with FLUX.2-klein. Word audio was generated with Qwen3-TTS and Piper. Music and sound effects were generated with Stable Audio 3."
            ),
            String(
                localized: "The Romanian voice is generated with Gemini TTS for all 450 words. No cloned reference recording ships."
            ),
            String(
                localized: "No accounts, no analytics, no tracking. The app makes no third-party requests except the optional world 2–3 downloads."
            ),
        ].joined(separator: "\n\n")
    }
}
