import SwiftUI

/// One of the level's three buckets: a coloured pail with the word's clue image
/// and one of three states.
///
/// - closed: the lid is on; the clue is hidden.
/// - open: the lid tips off and the clue shows, because the word panel is on
///   screen for this bucket.
/// - done: the word is solved; a check replaces the clue.
///
/// Every state has a shape cue, not only a colour, and the button speaks its
/// number and state.
struct BucketView: View {
    let number: Int
    let status: Bucket.Status
    let clueURL: URL?
    let word: String?
    let color: Color
    var onTap: () -> Void

    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        Button(action: onTap) {
            VStack(spacing: Theme.space2) {
                pail
                    .frame(height: 92)

                Text(caption)
                    .font(.nunito(12, weight: .heavy))
                    .foregroundStyle(status == .done ? Theme.ink : Theme.inkSoft)
                    .lineLimit(1)
                    .minimumScaleFactor(0.8)
                    .padding(.horizontal, Theme.space2)
                    .frame(minHeight: 24)
                    .background(
                        status == .done ? color.opacity(0.18) : Theme.paperDeep,
                        in: Capsule()
                    )
            }
            .frame(maxWidth: .infinity)
        }
        .buttonStyle(.plain)
        .accessibilityIdentifier("level.bucket.\(number - 1)")
        .accessibilityLabel(accessibilityLabel)
        .accessibilityValue(statusTitle)
    }

    // MARK: - Pail

    private var pail: some View {
        ZStack(alignment: .top) {
            BucketBodyShape()
                .fill(color)
                .overlay(alignment: .top) {
                    // A soft inner shadow line under the rim gives the pail depth.
                    RoundedRectangle(cornerRadius: 6, style: .continuous)
                        .fill(Theme.ink.opacity(0.10))
                        .frame(height: 5)
                        .padding(.horizontal, 9)
                        .padding(.top, 15)
                }

            clue

            rim
                .offset(y: 4)

            if status == .closed {
                lid
                    .offset(y: -2)
                    .transition(.offset(y: -10).combined(with: .opacity))
            }

            if status == .done {
                Image(systemName: "checkmark")
                    .font(.system(size: 30, weight: .black))
                    .foregroundStyle(Theme.cream)
                    .shadow(color: Theme.ink.opacity(0.2), radius: 0, x: 0, y: 2)
                    .frame(maxHeight: .infinity)
                    .accessibilityHidden(true)
            }
        }
        .animation(reduceMotion ? nil : .easeOut(duration: 0.2), value: status)
    }

    @ViewBuilder
    private var clue: some View {
        if status != .closed, let clueURL {
            ArtworkImage(url: clueURL, maxPixelSize: 170)
                .frame(width: 54, height: 54)
                .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
                .overlay(
                    RoundedRectangle(cornerRadius: 12, style: .continuous)
                        .strokeBorder(Theme.cream.opacity(0.6), lineWidth: 2)
                )
                .offset(y: 26)
                .accessibilityHidden(true)
        } else if status != .closed {
            Text("?")
                .font(.nunito(26, weight: .black))
                .foregroundStyle(Theme.cream.opacity(0.8))
                .offset(y: 26)
                .accessibilityHidden(true)
        }
    }

    private var rim: some View {
        RoundedRectangle(cornerRadius: 8, style: .continuous)
            .fill(color)
            .overlay(
                RoundedRectangle(cornerRadius: 8, style: .continuous)
                    .strokeBorder(Theme.ink.opacity(0.14), lineWidth: 2)
            )
            .frame(height: 18)
            .padding(.horizontal, 2)
    }

    private var lid: some View {
        ZStack {
            RoundedRectangle(cornerRadius: 8, style: .continuous)
                .fill(Theme.cream)

            RoundedRectangle(cornerRadius: 8, style: .continuous)
                .strokeBorder(Theme.ink.opacity(0.16), lineWidth: 2)

            RoundedRectangle(cornerRadius: 2)
                .fill(color.opacity(0.55))
                .frame(width: 10)
        }
        .frame(height: 20)
        .padding(.horizontal, 6)
        .shadow(color: Theme.ink.opacity(0.12), radius: 3, x: 0, y: 2)
        .accessibilityHidden(true)
    }

    // MARK: - Copy

    /// The pail's caption: the solved word, or the bucket number while the word
    /// is still hidden.
    private var caption: String {
        if status == .done, let word, !word.isEmpty {
            return word
        }
        return L10n.format("wordNumber", number)
    }

    private var statusTitle: String {
        switch status {
        case .closed: L10n.string("bucketClosed")
        case .open: L10n.string("bucketOpen")
        case .done: L10n.string("level_done")
        }
    }

    private var accessibilityLabel: String {
        if status == .done, let word, !word.isEmpty {
            return L10n.format("bucketDone", number, word)
        }
        return L10n.format("bucketNumber", number)
    }
}

/// A tapered pail body with a rounded bottom.
private struct BucketBodyShape: Shape {
    func path(in rect: CGRect) -> Path {
        var path = Path()
        let width = rect.width
        let height = rect.height

        path.move(to: CGPoint(x: rect.minX + width * 0.08, y: rect.minY + height * 0.16))
        path.addLine(to: CGPoint(x: rect.maxX - width * 0.08, y: rect.minY + height * 0.16))
        path.addLine(to: CGPoint(x: rect.maxX - width * 0.16, y: rect.maxY - height * 0.12))
        path.addQuadCurve(
            to: CGPoint(x: rect.maxX - width * 0.30, y: rect.maxY),
            control: CGPoint(x: rect.maxX - width * 0.16, y: rect.maxY)
        )
        path.addLine(to: CGPoint(x: rect.minX + width * 0.30, y: rect.maxY))
        path.addQuadCurve(
            to: CGPoint(x: rect.minX + width * 0.16, y: rect.maxY - height * 0.12),
            control: CGPoint(x: rect.minX + width * 0.16, y: rect.maxY)
        )
        path.closeSubpath()
        return path
    }
}
