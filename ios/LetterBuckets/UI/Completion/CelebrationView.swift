import SwiftUI

/// Paper confetti for the completion card.
///
/// Purely decorative: it never takes a tap and is hidden from VoiceOver. Reduce
/// Motion draws nothing at all rather than a frozen burst.
struct CelebrationView: View {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    @State private var falling = false

    private let pieces = ConfettiPiece.seeded

    var body: some View {
        GeometryReader { proxy in
            if !reduceMotion {
                ForEach(pieces) { piece in
                    RoundedRectangle(cornerRadius: 1.5, style: .continuous)
                        .fill(piece.color)
                        .frame(width: piece.width, height: piece.height)
                        .rotationEffect(.degrees(falling ? piece.spin : 0))
                        .position(
                            x: proxy.size.width * piece.x,
                            y: falling ? proxy.size.height + 48 : -48
                        )
                        .animation(
                            .linear(duration: piece.duration)
                                .delay(piece.delay)
                                .repeatForever(autoreverses: false),
                            value: falling
                        )
                }
                .onAppear { falling = true }
            }
        }
        .allowsHitTesting(false)
        .accessibilityHidden(true)
    }
}

/// A fixed, hand-picked scatter: deterministic, so a redraw never reshuffles
/// the confetti and no random source is needed.
private struct ConfettiPiece: Identifiable {
    let id: Int
    let x: CGFloat
    let width: CGFloat
    let height: CGFloat
    let delay: Double
    let duration: Double
    let spin: Double
    let color: Color

    static let seeded: [ConfettiPiece] = [
        ConfettiPiece(id: 0, x: 0.08, width: 7, height: 12, delay: 0.0, duration: 2.6, spin: 280, color: Theme.gold),
        ConfettiPiece(id: 1, x: 0.18, width: 6, height: 10, delay: 0.4, duration: 3.0, spin: -220, color: Theme.sage),
        ConfettiPiece(id: 2, x: 0.29, width: 8, height: 14, delay: 0.2, duration: 2.8, spin: 320, color: Theme.berry),
        ConfettiPiece(id: 3, x: 0.39, width: 6, height: 10, delay: 0.7, duration: 3.2, spin: -260, color: Theme.ochre),
        ConfettiPiece(id: 4, x: 0.50, width: 8, height: 13, delay: 0.1, duration: 2.7, spin: 300, color: Theme.gold),
        ConfettiPiece(id: 5, x: 0.61, width: 6, height: 10, delay: 0.5, duration: 3.1, spin: -240, color: Theme.sage),
        ConfettiPiece(id: 6, x: 0.71, width: 8, height: 14, delay: 0.3, duration: 2.9, spin: 260, color: Theme.berry),
        ConfettiPiece(id: 7, x: 0.82, width: 6, height: 10, delay: 0.8, duration: 3.3, spin: -300, color: Theme.cork),
        ConfettiPiece(id: 8, x: 0.92, width: 7, height: 12, delay: 0.15, duration: 2.5, spin: 220, color: Theme.ochre),
        ConfettiPiece(id: 9, x: 0.13, width: 5, height: 9, delay: 1.0, duration: 3.4, spin: -200, color: Theme.cork),
        ConfettiPiece(id: 10, x: 0.34, width: 5, height: 9, delay: 1.2, duration: 3.5, spin: 200, color: Theme.gold),
        ConfettiPiece(id: 11, x: 0.56, width: 5, height: 9, delay: 0.9, duration: 3.2, spin: -180, color: Theme.sage),
        ConfettiPiece(id: 12, x: 0.77, width: 5, height: 9, delay: 1.1, duration: 3.6, spin: 240, color: Theme.berry)
    ]
}
