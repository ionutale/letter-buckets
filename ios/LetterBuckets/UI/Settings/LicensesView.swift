import SwiftUI

/// The licenses and generated-asset credits, in the app. Every engine that made
/// shipped art, voice or music is named here, including the Romanian Gemini TTS
/// voice. There is no external link.
struct LicensesView: View {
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
                        .accessibilityIdentifier("licenses.body")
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
            BackButton(identifier: "licenses.back") { dismiss() }

            Text("Licenses")
                .font(.nunito(24, weight: .black))
                .foregroundStyle(Theme.ink)
                .accessibilityAddTraits(.isHeader)
                .accessibilityIdentifier("licenses.title")

            Spacer(minLength: Theme.space2)
        }
    }

    private var bodyText: String {
        [
            String(localized: "Letter Buckets code — MIT License."),
            String(localized: "Nunito — SIL Open Font License 1.1."),
            String(localized: "Illustrations — generated locally with FLUX.2-klein through mflux."),
            String(
                localized: "Word audio — generated locally with Qwen3-TTS (English, German and Italian), Piper (Romanian and Russian) and designed native Italian narrators."
            ),
            String(
                localized: "Music and sound effects — generated locally with Stable Audio 3 and the studio's procedural effects."
            ),
            String(
                localized: "Romanian voice — Gemini TTS for all 450 words. No MOSS or cloned reference recording is shipped."
            ),
            String(
                localized: "All assets are generated once and included in the app or its optional world packs. There are no third-party runtime assets, accounts, analytics or tracking."
            ),
        ].joined(separator: "\n\n")
    }
}
