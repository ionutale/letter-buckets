import SwiftUI

/// One summary number for the grown-ups progress view: a large value, a short
/// label and one VoiceOver sentence.
struct MetricCard: View {
    let value: String
    let title: String
    var accent = false
    let identifier: String

    var body: some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(value)
                .font(.nunito(30, weight: .black))
                .monospacedDigit()
                .foregroundStyle(Theme.ink)
                .lineLimit(1)
                .minimumScaleFactor(0.7)

            Text(title)
                .font(.nunito(13, weight: .bold))
                .foregroundStyle(Theme.inkSoft)
                .lineLimit(2)
                .minimumScaleFactor(0.8)
        }
        .frame(maxWidth: .infinity, minHeight: 92, alignment: .leading)
        .padding(Theme.space4)
        .background(
            accent ? Theme.sage.opacity(0.18) : Theme.paperDeep,
            in: RoundedRectangle(cornerRadius: Theme.radius, style: .continuous)
        )
        .overlay(
            RoundedRectangle(cornerRadius: Theme.radius, style: .continuous)
                .strokeBorder(Theme.border, lineWidth: 2)
        )
        .accessibilityElement(children: .ignore)
        .accessibilityIdentifier(identifier)
        .accessibilityLabel(L10n.format("labelValue", title, value))
    }
}
