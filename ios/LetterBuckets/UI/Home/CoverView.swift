import SwiftUI
import UIKit
import ImageIO

/// The paper cover: three fanned clue cards for the current level, the bucket
/// mascot below them, the tagline and the one big Play action.
///
/// Images are read from disk through a small `NSCache`, so re-rendering the
/// home never re-decodes the three cards and a missing file falls back to a
/// plain paper card.
struct CoverView: View {
    let clueURLs: [URL?]
    let level: Int
    let theme: String
    var onPlay: () -> Void

    @Environment(\.dynamicTypeSize) private var dynamicTypeSize

    var body: some View {
        VStack(spacing: Theme.space3) {
            // The fanned cards and mascot are decorative. At accessibility
            // sizes the large tagline and Play button need the room, and a
            // short phone (SE) would otherwise push Play below the fold.
            if !dynamicTypeSize.isAccessibilitySize {
                stage
            }

            Text(L10n.string("tagline"))
                .font(.nunito(15, weight: .semibold))
                .foregroundStyle(Theme.inkSoft)
                .multilineTextAlignment(.center)
                .fixedSize(horizontal: false, vertical: true)

            playButton
        }
    }

    // MARK: - Stage

    private var stage: some View {
        GeometryReader { proxy in
            let width = proxy.size.width
            let height = proxy.size.height
            let card = width * 0.36

            ZStack(alignment: .bottom) {
                RoundedRectangle(cornerRadius: min(width, height) * 0.22, style: .continuous)
                    .fill(Theme.ochre.opacity(0.10))
                    .overlay(
                        RoundedRectangle(
                            cornerRadius: min(width, height) * 0.22,
                            style: .continuous
                        )
                        .strokeBorder(Theme.ochre.opacity(0.18), lineWidth: 2)
                    )
                    .padding(.horizontal, width * 0.06)
                    .padding(.top, height * 0.02)
                    .padding(.bottom, height * 0.12)

                HStack(spacing: -card * 0.16) {
                    ForEach(Array(clueURLs.prefix(3).enumerated()), id: \.offset) { index, url in
                        clueCard(url, size: card)
                            .rotationEffect(.degrees(rotation(for: index)), anchor: .bottom)
                            .offset(y: verticalOffset(for: index, height: height))
                            .zIndex(zIndex(for: index))
                    }
                }
                .offset(y: -height * 0.26)

                BucketMascot()
                    .frame(width: width * 0.50, height: height * 0.40)
            }
        }
        .aspectRatio(1.35, contentMode: .fit)
        .frame(maxWidth: 380)
        .accessibilityHidden(true)
    }

    private func clueCard(_ url: URL?, size: CGFloat) -> some View {
        ZStack {
            Theme.paperDeep
            ArtworkImage(url: url)
        }
        .frame(width: size, height: size)
        .clipShape(RoundedRectangle(cornerRadius: Theme.radius, style: .continuous))
        .padding(4)
        .background(Theme.paper, in: RoundedRectangle(cornerRadius: Theme.radius, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: Theme.radius, style: .continuous)
                .strokeBorder(Theme.border, lineWidth: 2)
        )
        .shadow(color: Theme.ink.opacity(0.12), radius: 6, x: 0, y: 3)
    }

    private func rotation(for index: Int) -> Double {
        switch index {
        case 0: -10
        case 2: 10
        default: 0
        }
    }

    private func verticalOffset(for index: Int, height: CGFloat) -> CGFloat {
        switch index {
        case 0: height * 0.03
        case 2: height * 0.02
        default: 0
        }
    }

    private func zIndex(for index: Int) -> Double {
        switch index {
        case 0: 1
        case 2: 2
        default: 3
        }
    }

    // MARK: - Play

    private var playButton: some View {
        Button(action: onPlay) {
            VStack(spacing: 1) {
                Text(L10n.string("play"))
                    .font(.nunito(24, weight: .black))
                Text(L10n.format("levelTheme", level, theme))
                    .font(.nunito(12, weight: .bold))
                    .opacity(0.92)
                    .lineLimit(1)
                    .minimumScaleFactor(0.7)
            }
            .foregroundStyle(Theme.cream)
            .frame(maxWidth: 300, minHeight: 64)
            .background(Theme.ochre, in: Capsule())
            .overlay(Capsule().strokeBorder(Theme.ink.opacity(0.15), lineWidth: 2))
            .shadow(color: Theme.ink.opacity(0.22), radius: 0, x: 0, y: 4)
        }
        .buttonStyle(.plain)
        .accessibilityIdentifier("home.play")
        .accessibilityLabel(L10n.format("playLevel", level, theme))
    }
}

// MARK: - Bucket mascot

/// A simple hand-drawn bucket built from one body shape, a rim and a handle.
private struct BucketMascot: View {
    var body: some View {
        GeometryReader { proxy in
            let width = proxy.size.width
            let height = proxy.size.height

            ZStack(alignment: .bottom) {
                handle(width: width, height: height)

                BucketBodyShape()
                    .fill(Theme.sage)
                    .frame(width: width, height: height * 0.78)
                    .overlay(alignment: .top) {
                        RoundedRectangle(cornerRadius: height * 0.05, style: .continuous)
                            .fill(Theme.sage)
                            .frame(width: width * 0.94, height: height * 0.13)
                            .overlay(
                                RoundedRectangle(cornerRadius: height * 0.05, style: .continuous)
                                    .strokeBorder(Theme.ink.opacity(0.12), lineWidth: 2)
                            )
                            .offset(y: height * 0.05)
                    }
                    .overlay(alignment: .topLeading) {
                        RoundedRectangle(cornerRadius: height * 0.02)
                            .fill(Theme.cream.opacity(0.22))
                            .frame(width: width * 0.07, height: height * 0.42)
                            .offset(x: width * 0.18, y: height * 0.33)
                    }
            }
            .shadow(color: Theme.ink.opacity(0.18), radius: 0, x: 0, y: 6)
        }
    }

    private func handle(width: CGFloat, height: CGFloat) -> some View {
        Path { path in
            path.move(to: CGPoint(x: width * 0.22, y: height * 0.40))
            path.addCurve(
                to: CGPoint(x: width * 0.78, y: height * 0.40),
                control1: CGPoint(x: width * 0.22, y: height * 0.00),
                control2: CGPoint(x: width * 0.78, y: height * 0.00)
            )
        }
        .stroke(
            Theme.sage,
            style: StrokeStyle(lineWidth: max(5, width * 0.055), lineCap: .round)
        )
    }
}

private struct BucketBodyShape: Shape {
    func path(in rect: CGRect) -> Path {
        var path = Path()
        let width = rect.width
        let height = rect.height

        path.move(to: CGPoint(x: rect.minX + width * 0.10, y: rect.minY + height * 0.18))
        path.addLine(to: CGPoint(x: rect.maxX - width * 0.10, y: rect.minY + height * 0.18))
        path.addLine(to: CGPoint(x: rect.maxX - width * 0.16, y: rect.maxY - height * 0.12))
        path.addQuadCurve(
            to: CGPoint(x: rect.maxX - width * 0.28, y: rect.maxY),
            control: CGPoint(x: rect.maxX - width * 0.16, y: rect.maxY)
        )
        path.addLine(to: CGPoint(x: rect.minX + width * 0.28, y: rect.maxY))
        path.addQuadCurve(
            to: CGPoint(x: rect.minX + width * 0.16, y: rect.maxY - height * 0.12),
            control: CGPoint(x: rect.minX + width * 0.16, y: rect.maxY)
        )
        path.closeSubpath()
        return path
    }
}

// MARK: - Artwork

/// One local clue image with a paper placeholder. Loads on appearance and
/// caches the downsampled image by URL and target size, so the cover can be
/// rebuilt cheaply without keeping a full-resolution pair of pixels per card.
struct ArtworkImage: View {
    let url: URL?
    var maxPixelSize: CGFloat = 320

    @State private var image: UIImage?

    var body: some View {
        Group {
            if let image {
                Image(uiImage: image)
                    .resizable()
                    .scaledToFill()
            } else {
                Theme.paperDeep
            }
        }
        .clipped()
        .onAppear(perform: load)
        .onChange(of: url) { _, _ in load() }
    }

    private func load() {
        image = url.flatMap {
            ArtworkCache.shared.image(for: $0, maxPixelSize: maxPixelSize)
        }
    }
}

/// A deliberately small, bounded cache: 24 MB is enough for a screenful of
/// clues and stops repeated disk reads while the home is on screen.
///
/// Images are decoded through ImageIO at the caller's target size. The Word
/// Book's 150 chips and the album's 50 slots never need full-size pixels, and a
/// thumbnail costs a fraction of the memory of the source art.
@MainActor
final class ArtworkCache {
    static let shared = ArtworkCache()

    private let cache = NSCache<NSString, UIImage>()

    private init() {
        cache.totalCostLimit = 24 * 1024 * 1024
    }

    func image(for url: URL, maxPixelSize: CGFloat = 320) -> UIImage? {
        let pixelSize = max(1, Int(maxPixelSize.rounded(.up)))
        let key = "\(url.path)#\(pixelSize)" as NSString
        if let cached = cache.object(forKey: key) {
            return cached
        }

        guard let image = Self.downsample(url: url, maxPixelSize: pixelSize) else {
            return nil
        }
        let cost = Int(image.size.width * image.size.height * 4)
        cache.setObject(image, forKey: key, cost: cost)
        return image
    }

    private static func downsample(url: URL, maxPixelSize: Int) -> UIImage? {
        guard let source = CGImageSourceCreateWithURL(url as CFURL, nil) else {
            return nil
        }
        let options: [CFString: Any] = [
            kCGImageSourceCreateThumbnailFromImageAlways: true,
            kCGImageSourceCreateThumbnailWithTransform: true,
            kCGImageSourceThumbnailMaxPixelSize: maxPixelSize,
            kCGImageSourceShouldCacheImmediately: true
        ]
        guard let image = CGImageSourceCreateThumbnailAtIndex(
            source,
            0,
            options as CFDictionary
        ) else {
            return nil
        }
        return UIImage(cgImage: image)
    }
}
