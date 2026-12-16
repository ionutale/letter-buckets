import Foundation

/// The chapter emblem stickers, shared by the level map tabs and the album
/// spreads so the two screens never drift apart. One sticker per world and
/// chapter, named `chapter_<world>_<chapter>` in the asset catalog.
enum ChapterStyle {
    static func assetName(for world: WorldID, chapter: Int) -> String {
        let valid = (1...ProgressRules.chapterCount).contains(chapter) ? chapter : 1
        return "chapter_\(world.rawValue)_\(valid)"
    }
}
