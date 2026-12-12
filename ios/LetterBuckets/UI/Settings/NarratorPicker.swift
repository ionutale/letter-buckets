import SwiftUI

/// The five Italian narrators, single-sourced from `ContentBundle.voices` (R21).
/// The selected row carries a checkmark and an accessibility value; tapping a
/// row selects it and plays a short Italian preview, while the speaker replays
/// the preview without changing the selection.
struct NarratorPicker: View {
    let voices: [Voice]
    let selected: String
    let onSelect: (Voice) -> Void
    let onPreview: (Voice) -> Void

    @State private var previewedName: String?

    private var selectedVoice: Voice? {
        voices.first { $0.id == selected }
            ?? voices.first { $0.isDefault }
            ?? voices.first
    }

    var body: some View {
        VStack(alignment: .leading, spacing: Theme.space2) {
            Text(L10n.format("narratorCurrent", selectedVoice?.name ?? ""))
                .font(.nunito(13, weight: .bold))
                .foregroundStyle(Theme.inkSoft)
                .accessibilityIdentifier("settings.narrator.current")

            ForEach(voices) { voice in
                row(voice)
            }

            Text(previewText)
                .font(.nunito(12, weight: .semibold))
                .foregroundStyle(Theme.inkSoft)
                .accessibilityIdentifier("settings.narrator.preview")

            Text(L10n.string("narratorTapPreview"))
                .font(.nunito(11, weight: .semibold))
                .foregroundStyle(Theme.inkSoft.opacity(0.85))
                .fixedSize(horizontal: false, vertical: true)

            Text(L10n.string("narratorUsedForItalian"))
                .font(.nunito(11, weight: .semibold))
                .foregroundStyle(Theme.inkSoft.opacity(0.85))
                .fixedSize(horizontal: false, vertical: true)
        }
    }

    private var previewText: String {
        if let previewedName {
            return L10n.format("narratorPreviewing", previewedName)
        }
        return L10n.string("narratorTapPreview")
    }

    private func row(_ voice: Voice) -> some View {
        let isSelected = voice.id == (selectedVoice?.id ?? selected)

        return HStack(spacing: Theme.space2) {
            Button {
                onSelect(voice)
                preview(voice)
            } label: {
                HStack(spacing: Theme.space2) {
                    Text(voice.name)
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
                .padding(.leading, Theme.space3)
                .frame(maxWidth: .infinity, minHeight: 52, alignment: .leading)
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityIdentifier("settings.narrator.\(voice.id)")
            .accessibilityLabel(voice.name)
            .accessibilityValue(L10n.string(isSelected ? "selected" : "notSelected"))
            .accessibilityAddTraits(isSelected ? .isSelected : [])

            Button {
                preview(voice)
            } label: {
                Image(systemName: "speaker.wave.2.fill")
                    .font(.system(size: 16, weight: .bold))
                    .foregroundStyle(Theme.ochre)
                    .frame(width: 48, height: 52)
                    .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityIdentifier("settings.narrator.\(voice.id).preview")
            .accessibilityLabel(L10n.format("previewVoice", voice.name))
        }
        .frame(minHeight: 52)
        .background(Theme.paper, in: RoundedRectangle(cornerRadius: Theme.radiusSmall, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: Theme.radiusSmall, style: .continuous)
                .strokeBorder(isSelected ? Theme.ochre : Theme.border, lineWidth: isSelected ? 3 : 2)
        )
    }

    private func preview(_ voice: Voice) {
        previewedName = voice.name
        onPreview(voice)
    }
}
