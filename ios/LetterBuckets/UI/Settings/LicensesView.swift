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

            Text(L10n.string("licenses"))
                .font(.nunito(24, weight: .black))
                .foregroundStyle(Theme.ink)
                .accessibilityAddTraits(.isHeader)
                .accessibilityIdentifier("licenses.title")

            Spacer(minLength: Theme.space2)
        }
    }

    private var bodyText: String {
        (1...7)
            .map { L10n.string("licensesBody\($0)") }
            .joined(separator: "\n\n")
    }
}
