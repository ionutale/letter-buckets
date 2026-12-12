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

    /// A Nunito face that scales with Dynamic Type. Labels and headings use
    /// this; fixed-size letter tiles use `tileNunito` so a word row never
    /// reflows away from its slots at accessibility sizes.
    ///
    /// `relativeTo` is the text style whose scaling curve the size follows.
    static func nunito(
        _ size: CGFloat,
        weight: Font.Weight = .regular,
        relativeTo textStyle: Font.TextStyle = .body
    ) -> Font {
        let name = postScriptName(for: weight)
        if UIFont(name: name, size: size) != nil {
            return .custom(name, size: size, relativeTo: textStyle)
        }
        let scaled = UIFontMetrics(forTextStyle: textStyle.uiTextStyle)
            .scaledValue(for: size)
        return .system(size: scaled, weight: weight, design: .rounded)
    }

    /// A Nunito face with a stable point size. Used by the letter tiles and the
    /// slot row, whose geometry is derived from the word length, not the text
    /// setting.
    static func tileNunito(_ size: CGFloat, weight: Font.Weight = .black) -> Font {
        let name = postScriptName(for: weight)
        if UIFont(name: name, size: size) != nil {
            return .custom(name, fixedSize: size)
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
    static func nunito(
        _ size: CGFloat,
        weight: Font.Weight = .regular,
        relativeTo textStyle: Font.TextStyle = .body
    ) -> Font {
        Theme.nunito(size, weight: weight, relativeTo: textStyle)
    }

    static func tileNunito(_ size: CGFloat, weight: Font.Weight = .black) -> Font {
        Theme.tileNunito(size, weight: weight)
    }
}

private extension Font.TextStyle {
    var uiTextStyle: UIFont.TextStyle {
        switch self {
        case .largeTitle: .largeTitle
        case .title: .title1
        case .title2: .title2
        case .title3: .title3
        case .headline: .headline
        case .subheadline: .subheadline
        case .body: .body
        case .callout: .callout
        case .footnote: .footnote
        case .caption: .caption1
        case .caption2: .caption2
        @unknown default: .body
        }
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
