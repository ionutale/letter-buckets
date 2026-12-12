import Foundation

/// The five chapter emblems, shared by the level map tabs and the album spreads
/// so the two screens never drift apart.
enum ChapterStyle {
    private static let symbols = [
        "house.fill",
        "carrot.fill",
        "building.2.fill",
        "leaf.fill",
        "globe.europe.africa.fill"
    ]

    static func symbol(for chapter: Int) -> String {
        symbols.indices.contains(chapter - 1) ? symbols[chapter - 1] : "book.fill"
    }
}
