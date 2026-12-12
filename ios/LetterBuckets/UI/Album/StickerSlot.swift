import SwiftUI
import UIKit

/// One album slot. A filled slot shows the level sticker through the shared
/// `ArtworkCache` and opens the level; an empty slot shows its level number and
/// the paper frame that waits to be filled.
///
/// A missing or unreadable sticker falls back to the level number instead of a
/// blank tile, so a deleted or unfinished pack never breaks the page.
struct StickerSlot: View {
    let level: Int
    let theme: String
    let url: URL?
    let isFilled: Bool
    var onOpen: () -> Void

    @State private var image: UIImage?

    var body: some View {
        Group {
            if isFilled {
                Button(action: onOpen) {
                    stickerArt
                }
                .buttonStyle(.plain)
                .accessibilityIdentifier("album.slot.\(level)")
                .accessibilityLabel(
                    String(localized: "Sticker for \(theme), level \(level)")
                )
                .accessibilityHint(String(localized: "Opens the level"))
            } else {
                Text("\(level)")
                    .font(.nunito(12, weight: .heavy))
                    .foregroundStyle(Theme.inkSoft)
                    .frame(maxWidth: .infinity)
                    .aspectRatio(1, contentMode: .fit)
                    .background(Theme.paper.opacity(0.4))
                    .overlay(
                        RoundedRectangle(cornerRadius: Theme.radiusSmall, style: .continuous)
                            .strokeBorder(
                                Theme.border,
                                style: StrokeStyle(lineWidth: 2, dash: [4, 3])
                            )
                    )
                    .accessibilityElement(children: .ignore)
                    .accessibilityIdentifier("album.slot.\(level)")
                    .accessibilityLabel(String(localized: "Level \(level), empty"))
            }
        }
        .onAppear(perform: load)
        .onChange(of: url) { _, _ in load() }
    }

    private var stickerArt: some View {
        ZStack {
            Theme.paper

            if let image {
                Image(uiImage: image)
                    .resizable()
                    .scaledToFill()
            } else {
                Text("\(level)")
                    .font(.nunito(14, weight: .black))
                    .foregroundStyle(Theme.inkSoft)
            }
        }
        .aspectRatio(1, contentMode: .fit)
        .clipShape(RoundedRectangle(cornerRadius: 11, style: .continuous))
        .padding(3)
        .background(
            Theme.paper,
            in: RoundedRectangle(cornerRadius: Theme.radiusSmall, style: .continuous)
        )
        .overlay(
            RoundedRectangle(cornerRadius: Theme.radiusSmall, style: .continuous)
                .strokeBorder(Theme.border, lineWidth: 2)
        )
        .shadow(color: Theme.ink.opacity(0.12), radius: 3, x: 0, y: 2)
        .rotationEffect(.degrees(level.isMultiple(of: 2) ? 1.5 : -1.5))
    }

    private func load() {
        guard isFilled, let url else {
            image = nil
            return
        }
        image = ArtworkCache.shared.image(for: url)
    }
}
