import SwiftUI

/// One volume channel. The save has one `Volumes` value with music, voice and
/// SFX (R25); each slider writes the whole struct through `AppModel`, which
/// applies it to the engine and persists it.
struct VolumeSlider: View {
    let title: String
    let identifier: String
    let value: Double
    let onChange: (Double) -> Void

    private var percent: Int {
        Int((min(max(value, 0), 1) * 100).rounded())
    }

    var body: some View {
        VStack(alignment: .leading, spacing: Theme.space1) {
            HStack(spacing: Theme.space2) {
                Text(title)
                    .font(.nunito(14, weight: .bold))
                    .foregroundStyle(Theme.ink)

                Spacer(minLength: Theme.space2)

                Text(L10n.format("percent", percent))
                    .font(.nunito(12, weight: .heavy))
                    .foregroundStyle(Theme.inkSoft)
                    .monospacedDigit()
                    .accessibilityIdentifier("\(identifier).value")
            }

            Slider(
                value: Binding(get: { value }, set: onChange),
                in: 0...1,
                step: 0.01
            )
            .tint(Theme.ochre)
            .accessibilityIdentifier(identifier)
            .accessibilityLabel(title)
            .accessibilityValue(L10n.format("percentSpoken", percent))
        }
    }
}
