import SwiftUI
import UIKit

/// The new sticker on the completion card.
///
/// The image is read through the shared `ArtworkCache`, so the P1 file in the
/// bundle and a P2/P3 file from a downloaded pack share one decode. A missing
/// or unreadable file leaves a paper frame with a star instead of crashing or
/// showing a broken image.
struct StickerView: View {
    let url: URL?

    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    @State private var image: UIImage?
    @State private var shown = false

    var body: some View {
        ZStack {
            Theme.paperDeep

            if let image {
                Image(uiImage: image)
                    .resizable()
                    .scaledToFill()
            } else {
                Image(systemName: "star.fill")
                    .font(.system(size: 38, weight: .bold))
                    .foregroundStyle(Theme.gold)
            }
        }
        .frame(width: 104, height: 104)
        .clipShape(RoundedRectangle(cornerRadius: 22, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 22, style: .continuous)
                .strokeBorder(Theme.border, lineWidth: 3)
        )
        .shadow(color: Theme.ink.opacity(0.16), radius: 8, x: 0, y: 4)
        .scaleEffect(shown ? 1 : 0.72)
        .rotationEffect(.degrees(shown ? 0 : -6))
        .opacity(shown ? 1 : 0)
        .animation(
            reduceMotion
                ? nil
                : .spring(response: 0.55, dampingFraction: 0.62).delay(0.12),
            value: shown
        )
        .onAppear {
            load()
            shown = true
        }
        .onChange(of: url) { _, _ in load() }
        .accessibilityElement(children: .ignore)
        .accessibilityIdentifier("complete.sticker")
        .accessibilityLabel(L10n.string("sticker_new"))
    }

    private func load() {
        image = url.flatMap { ArtworkCache.shared.image(for: $0, maxPixelSize: 208) }
    }
}
