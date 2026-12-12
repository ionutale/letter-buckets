import SwiftUI

/// The three game modes as cards. The mode only changes the manual hint reserve;
/// automatic hints are always free.
struct ModePicker: View {
    let selected: GameMode
    let onSelect: (GameMode) -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: Theme.space3) {
            HStack(spacing: Theme.space2) {
                ForEach(GameMode.allCases) { mode in
                    card(mode)
                }
            }

            Text(L10n.string("hints_automatic_free"))
                .font(.nunito(12, weight: .semibold))
                .foregroundStyle(Theme.inkSoft)
                .fixedSize(horizontal: false, vertical: true)
        }
    }

    private func card(_ mode: GameMode) -> some View {
        let isSelected = mode == selected

        return Button(action: { onSelect(mode) }) {
            VStack(alignment: .leading, spacing: 3) {
                HStack(spacing: 4) {
                    Text(title(for: mode))
                        .font(.nunito(15, weight: .black))
                        .foregroundStyle(Theme.ink)
                        .lineLimit(1)
                        .minimumScaleFactor(0.8)

                    Spacer(minLength: 0)

                    if isSelected {
                        Image(systemName: "checkmark")
                            .font(.system(size: 11, weight: .black))
                            .foregroundStyle(Theme.ochre)
                    }
                }

                Text(detail(for: mode))
                    .font(.nunito(11, weight: .semibold))
                    .foregroundStyle(Theme.inkSoft)
                    .fixedSize(horizontal: false, vertical: true)
            }
            .padding(Theme.space2)
            .frame(maxWidth: .infinity, minHeight: 84, alignment: .topLeading)
            .background(Theme.paper, in: RoundedRectangle(cornerRadius: Theme.radiusSmall, style: .continuous))
            .overlay(
                RoundedRectangle(cornerRadius: Theme.radiusSmall, style: .continuous)
                    .strokeBorder(isSelected ? Theme.ochre : Theme.border, lineWidth: isSelected ? 3 : 2)
            )
        }
        .buttonStyle(.plain)
        .accessibilityIdentifier("settings.mode.\(mode.rawValue)")
        .accessibilityLabel(L10n.format("labelValue", title(for: mode), detail(for: mode)))
        .accessibilityValue(L10n.string(isSelected ? "selected" : "notSelected"))
        .accessibilityAddTraits(isSelected ? .isSelected : [])
    }

    private func title(for mode: GameMode) -> String {
        switch mode {
        case .easy: L10n.string("mode_easy")
        case .medium: L10n.string("mode_medium")
        case .hard: L10n.string("mode_hard")
        }
    }

    private func detail(for mode: GameMode) -> String {
        switch mode {
        case .easy: L10n.string("mode_easy_desc")
        case .medium: L10n.string("mode_medium_desc")
        case .hard: L10n.string("mode_hard_desc")
        }
    }
}
