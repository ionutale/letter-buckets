import SwiftUI

/// The release language names, each in its own language. Selecting a row
/// applies the language immediately and keeps every language's progress
/// separate; parked languages wait for a future update.
struct LanguagePicker: View {
    let selected: AppLanguage
    let onSelect: (AppLanguage) -> Void

    private let columns = [
        GridItem(.flexible(), spacing: Theme.space2),
        GridItem(.flexible(), spacing: Theme.space2),
    ]

    var body: some View {
        VStack(alignment: .leading, spacing: Theme.space3) {
            LazyVGrid(columns: columns, spacing: Theme.space2) {
                ForEach(AppLanguage.releaseCases) { language in
                    row(language)
                }
            }

            Text(L10n.string("languageKeepsProgress"))
                .font(.nunito(12, weight: .semibold))
                .foregroundStyle(Theme.inkSoft)
                .fixedSize(horizontal: false, vertical: true)
        }
    }

    private func row(_ language: AppLanguage) -> some View {
        let isSelected = language == selected

        return Button(action: { onSelect(language) }) {
            HStack(spacing: Theme.space2) {
                Text(language.nativeName)
                    .font(.nunito(16, weight: .heavy))
                    .foregroundStyle(Theme.ink)
                    .lineLimit(1)
                    .minimumScaleFactor(0.8)

                Spacer(minLength: 0)

                if isSelected {
                    Image(systemName: "checkmark")
                        .font(.system(size: 13, weight: .black))
                        .foregroundStyle(Theme.ochre)
                }
            }
            .padding(.horizontal, Theme.space3)
            .frame(maxWidth: .infinity, minHeight: 52, alignment: .leading)
            .background(Theme.paper, in: RoundedRectangle(cornerRadius: Theme.radiusSmall, style: .continuous))
            .overlay(
                RoundedRectangle(cornerRadius: Theme.radiusSmall, style: .continuous)
                    .strokeBorder(isSelected ? Theme.ochre : Theme.border, lineWidth: isSelected ? 3 : 2)
            )
        }
        .buttonStyle(.plain)
        .accessibilityIdentifier("settings.language.\(language.rawValue)")
        .accessibilityLabel(language.nativeName)
        .accessibilityValue(L10n.string(isSelected ? "selected" : "notSelected"))
        .accessibilityAddTraits(isSelected ? .isSelected : [])
    }
}
