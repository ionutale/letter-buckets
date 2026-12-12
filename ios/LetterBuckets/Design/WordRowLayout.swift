import CoreGraphics

/// The word row's one geometry rule, shared by the view and its layout tests.
///
/// Eight letters at the 44 pt control target cannot fit a 320 pt screen:
/// 8 × 44 + 7 × 4 = 380 pt. The row therefore keeps the letters whole and
/// records the narrow-phone size (~32.5 pt). The tray below is the primary
/// 44 pt target; a child can always place through tap-tile-then-gap or the
/// hint chain.
enum WordRowLayout {
    static let spacing: CGFloat = 4
    static let maximumTileSize: CGFloat = 52

    static func tileSize(forWidth width: CGFloat, letterCount: Int) -> CGFloat {
        let count = max(1, letterCount)
        let available = width - CGFloat(count - 1) * spacing
        return min(maximumTileSize, available / CGFloat(count))
    }
}
