import Foundation

/// One Game Center achievement, mirrored from local progress.
///
/// The localised title and description live in the string catalog (Task 17);
/// `titleKey` and `descriptionKey` are the stable keys it uses. `imageName` is
/// the 512×512 PNG under `ios/AppStore/achievements/` (also listed in
/// `docs/ios/achievements.csv`).
struct Achievement: Equatable, Identifiable {
    let id: String
    let titleKey: String
    let descriptionKey: String
    let points: Int
    let imageName: String
}

/// A progress snapshot shaped for achievement evaluation.
///
/// `clearedLevels` carries one world total per language so chapter and world
/// achievements can unlock in any language. Milestones deliberately use the
/// best *single* language total, never a sum across languages.
struct AchievementProgress: Equatable {
    var clearedLevels: [AppLanguage: [WorldID: Int]]
    var wordsCompleted: [AppLanguage: Int]

    init(
        clearedLevels: [AppLanguage: [WorldID: Int]] = [:],
        wordsCompleted: [AppLanguage: Int] = [:]
    ) {
        self.clearedLevels = clearedLevels
        self.wordsCompleted = wordsCompleted
    }

    /// A non-negative, in-range cleared-level count for one world.
    func cleared(in world: WorldID, language: AppLanguage) -> Int {
        let value = clearedLevels[language]?[world] ?? 0
        return min(max(0, value), ProgressRules.maxLevel)
    }

    /// Every level cleared in one language across the three worlds.
    func clearedLevels(in language: AppLanguage) -> Int {
        WorldID.allCases.reduce(0) { $0 + cleared(in: $1, language: language) }
    }

    /// The best single-language cleared-level total.
    var bestLevelsCleared: Int {
        AppLanguage.allCases.map(clearedLevels(in:)).max() ?? 0
    }

    /// The best single-language completed-word total.
    var bestWordsCompleted: Int {
        AppLanguage.allCases
            .map { max(0, wordsCompleted[$0] ?? 0) }
            .max() ?? 0
    }

    /// A chapter is earned when any language has cleared its ten levels.
    func hasCleared(world: WorldID, chapter: Int) -> Bool {
        guard (1...ProgressRules.chapterCount).contains(chapter) else { return false }
        let threshold = chapter * ProgressRules.levelsPerChapter
        return AppLanguage.allCases.contains {
            cleared(in: world, language: $0) >= threshold
        }
    }

    /// A world is complete when any language has cleared all fifty levels.
    func hasCompleted(world: WorldID) -> Bool {
        AppLanguage.allCases.contains {
            cleared(in: world, language: $0) >= ProgressRules.maxLevel
        }
    }
}

/// The 23 achievement definitions: 15 chapter completions, 3 world completions
/// and 5 milestones. The catalog is the source of truth for ids, points, stable
/// string keys and the English copy in `docs/ios/achievements.csv`.
enum AchievementCatalog {
    // MARK: - Identity

    static let chapterIDs: [String] = WorldID.allCases.flatMap { world in
        (1...ProgressRules.chapterCount).map { chapterID(world: world, chapter: $0) }
    }

    static let worldIDs: [String] = WorldID.allCases.map { worldID($0) }

    static let milestoneIDs: [String] = [
        "levels_10",
        "levels_50",
        "levels_100",
        "levels_150",
        "words_450"
    ]

    /// Every achievement, in the packet's order: chapters, worlds, milestones.
    static let all: [Achievement] = chapterAchievements
        + worldAchievements
        + milestoneAchievements

    private static let chapterAchievements: [Achievement] = chapterIDs.map { id in
        Achievement(
            id: id,
            titleKey: titleKey(id),
            descriptionKey: descriptionKey(id),
            points: 10,
            imageName: imageName(id)
        )
    }

    private static let worldAchievements: [Achievement] = worldIDs.map { id in
        Achievement(
            id: id,
            titleKey: titleKey(id),
            descriptionKey: descriptionKey(id),
            points: 50,
            imageName: imageName(id)
        )
    }

    private static let milestoneAchievements: [Achievement] = milestoneIDs.map { id in
        Achievement(
            id: id,
            titleKey: titleKey(id),
            descriptionKey: descriptionKey(id),
            points: milestonePoints[id] ?? 0,
            imageName: imageName(id)
        )
    }

    private static let byID: [String: Achievement] = Dictionary(
        uniqueKeysWithValues: all.map { ($0.id, $0) }
    )

    static let milestonePoints: [String: Int] = [
        "levels_10": 10,
        "levels_50": 25,
        "levels_100": 50,
        "levels_150": 75,
        "words_450": 100
    ]

    // MARK: - Lookup

    static func chapterID(world: WorldID, chapter: Int) -> String {
        "chapter_\(world.rawValue)_\(chapter)"
    }

    static func worldID(_ world: WorldID) -> String {
        "world_\(world.rawValue)"
    }

    static func achievement(id: String) -> Achievement? {
        byID[id]
    }

    static func chapter(world: WorldID, chapter: Int) -> Achievement {
        guard let achievement = byID[chapterID(world: world, chapter: chapter)] else {
            preconditionFailure("No achievement for \(world.rawValue) chapter \(chapter).")
        }
        return achievement
    }

    static func world(_ world: WorldID) -> Achievement {
        guard let achievement = byID[worldID(world)] else {
            preconditionFailure("No achievement for world \(world.rawValue).")
        }
        return achievement
    }

    // MARK: - Milestones

    /// The milestones reached by the given totals, in catalog order.
    ///
    /// Pure and monotonic: a caller can pass the same totals twice and get the
    /// same list. `GameCenterService` is what remembers which ids were already
    /// reported, so a threshold fires once.
    static func milestones(levelsCleared: Int, wordsCompleted: Int) -> [Achievement] {
        var earned: [Achievement] = []
        if levelsCleared >= 10 { earned.append(milestoneAchievements[0]) }
        if levelsCleared >= 50 { earned.append(milestoneAchievements[1]) }
        if levelsCleared >= 100 { earned.append(milestoneAchievements[2]) }
        if levelsCleared >= 150 { earned.append(milestoneAchievements[3]) }
        if wordsCompleted >= allWordsCount { earned.append(milestoneAchievements[4]) }
        return earned
    }

    /// All achievements the snapshot has earned, in catalog order.
    static func unlocked(for progress: AchievementProgress) -> [Achievement] {
        var earned: [Achievement] = []

        for world in WorldID.allCases {
            for chapter in 1...ProgressRules.chapterCount
            where progress.hasCleared(world: world, chapter: chapter) {
                earned.append(Self.chapter(world: world, chapter: chapter))
            }
        }
        for world in WorldID.allCases where progress.hasCompleted(world: world) {
            earned.append(Self.world(world))
        }
        earned.append(contentsOf: milestones(
            levelsCleared: progress.bestLevelsCleared,
            wordsCompleted: progress.bestWordsCompleted
        ))
        return earned
    }

    // MARK: - Copy

    /// 150 levels × 3 words × 3 worlds = 450 words in one language.
    static let allWordsCount =
        ProgressRules.maxLevel * ProgressRules.wordsPerLevel * WorldID.allCases.count

    static let englishTitles: [String: String] = {
        var titles: [String: String] = [:]
        for world in WorldID.allCases {
            for chapter in 1...ProgressRules.chapterCount {
                titles[chapterID(world: world, chapter: chapter)] =
                    chapterNames["\(world.rawValue)_\(chapter)"] ?? "Chapter \(chapter)"
            }
            titles[worldID(world)] = "World \(world.number) complete"
        }
        titles["levels_10"] = "First ten levels"
        titles["levels_50"] = "Fifty levels"
        titles["levels_100"] = "One hundred levels"
        titles["levels_150"] = "All 150 levels"
        titles["words_450"] = "Every word"
        return titles
    }()

    static let englishDescriptions: [String: String] = {
        var descriptions: [String: String] = [:]
        for world in WorldID.allCases {
            for chapter in 1...ProgressRules.chapterCount {
                let name = chapterNames["\(world.rawValue)_\(chapter)"] ?? "Chapter \(chapter)"
                descriptions[chapterID(world: world, chapter: chapter)] =
                    "Clear all ten levels of World \(world.number), Chapter \(chapter): \(name)."
            }
            descriptions[worldID(world)] =
                "Finish all fifty levels of World \(world.number)."
        }
        descriptions["levels_10"] = "Clear 10 levels in one language."
        descriptions["levels_50"] = "Clear 50 levels in one language."
        descriptions["levels_100"] = "Clear 100 levels in one language."
        descriptions["levels_150"] = "Clear all 150 levels in one language."
        descriptions["words_450"] = "Complete all 450 words in one language."
        return descriptions
    }()

    /// English chapter names from the exported content, keyed `p1_1`…`p3_5`.
    /// Task 17 replaces these with the localised string catalog while keeping
    /// the same achievement ids and keys.
    private static let chapterNames: [String: String] = [
        "p1_1": "Home & Garden",
        "p1_2": "Farm & Animals",
        "p1_3": "Town & Journeys",
        "p1_4": "Nature & Weather",
        "p1_5": "Big Wide World",
        "p2_1": "Around the house",
        "p2_2": "In the city",
        "p2_3": "Machines",
        "p2_4": "Wild places",
        "p2_5": "Fairy tales",
        "p3_1": "Me and others",
        "p3_2": "At the table",
        "p3_3": "Festivals",
        "p3_4": "Sky and earth",
        "p3_5": "Stories and heroes"
    ]

    private static func titleKey(_ id: String) -> String {
        "achievement.\(id).title"
    }

    private static func descriptionKey(_ id: String) -> String {
        "achievement.\(id).description"
    }

    private static func imageName(_ id: String) -> String {
        "\(id).png"
    }
}

extension Achievement {
    /// The English copy shipped in the App Store Connect packet. Localisation
    /// lives in the string catalog under `titleKey`/`descriptionKey`.
    var englishTitle: String {
        AchievementCatalog.englishTitles[id] ?? id
    }

    var englishDescription: String {
        AchievementCatalog.englishDescriptions[id] ?? ""
    }
}
