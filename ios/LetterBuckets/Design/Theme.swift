import SwiftUI
import UIKit

/// Design tokens ported from the web palette in `src/lib/styles/tokens.css`.
/// The app is light-only; the paper-and-ink art direction is the product.
enum Theme {
    // MARK: Colour

    static let paper = Color(lbHex: 0xFDF6E9)
    static let paperDeep = Color(lbHex: 0xF9ECD2)
    static let ink = Color(lbHex: 0x4A3B2F)
    static let inkSoft = Color(lbHex: 0x6F5E4C)
    static let border = Color(lbHex: 0xE3D3B7)
    static let sage = Color(lbHex: 0x74A72F)
    static let ochre = Color(lbHex: 0xE8871F)
    static let berry = Color(lbHex: 0xC64F78)
    static let gold = Color(lbHex: 0xF5B73C)
    static let cream = Color(lbHex: 0xFFF8EA)
    static let cork = Color(lbHex: 0xD9B98C)

    // MARK: Spacing

    static let space1: CGFloat = 4
    static let space2: CGFloat = 8
    static let space3: CGFloat = 12
    static let space4: CGFloat = 16
    static let space5: CGFloat = 24
    static let space6: CGFloat = 32

    static let radius: CGFloat = 20
    static let radiusSmall: CGFloat = 12

    // MARK: Type

    /// Nunito when its PostScript faces are bundled, otherwise the rounded
    /// system font. Task 17 adds the `Nunito-*.ttf` files and `UIAppFonts`.
    static func nunito(_ size: CGFloat, weight: Font.Weight = .regular) -> Font {
        let name = postScriptName(for: weight)
        if UIFont(name: name, size: size) != nil {
            return .custom(name, size: size)
        }
        return .system(size: size, weight: weight, design: .rounded)
    }

    private static func postScriptName(for weight: Font.Weight) -> String {
        switch weight {
        case .ultraLight, .thin, .light, .regular:
            return "Nunito-Regular"
        case .medium, .semibold:
            return "Nunito-SemiBold"
        case .bold:
            return "Nunito-Bold"
        case .heavy, .black:
            return "Nunito-ExtraBold"
        default:
            return "Nunito-Regular"
        }
    }
}

extension Font {
    static func nunito(_ size: CGFloat, weight: Font.Weight = .regular) -> Font {
        Theme.nunito(size, weight: weight)
    }
}

private extension Color {
    init(lbHex hex: UInt32) {
        self.init(
            red: Double((hex >> 16) & 0xFF) / 255,
            green: Double((hex >> 8) & 0xFF) / 255,
            blue: Double(hex & 0xFF) / 255
        )
    }
}
