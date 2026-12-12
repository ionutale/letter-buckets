import XCTest
@testable import LetterBuckets

/// The static achievement catalog: 23 unique ids, the exact point table, the
/// chapter/world lookups and the milestone thresholds.
///
/// The catalog is pure data, so these tests need no Game Center, no network and
/// no save. The service's idempotent reporting is covered by
/// `GameCenterServiceTests`; here the thresholds only have to map correctly.
final class AchievementTests: XCTestCase {
    // MARK: - Shape

    func testTheCatalogContainsTwentyThreeUniqueAchievements() {
        let all = AchievementCatalog.all

        XCTAssertEqual(all.count, 23, "The spec ships exactly 23 achievements.")
        XCTAssertEqual(Set(all.map(\.id)).count, 23, "Every achievement id is unique.")
        XCTAssertEqual(
            Set(all.map(\.titleKey)).count,
            23,
            "Every achievement needs its own title key."
        )
        XCTAssertEqual(
            Set(all.map(\.descriptionKey)).count,
            23,
            "Every achievement needs its own description key."
        )
        XCTAssertEqual(
            Set(all.map(\.imageName)).count,
            23,
            "Every achievement needs its own 512x512 image."
        )
    }

    func testThereAreFifteenChaptersThreeWorldsAndFiveMilestones() {
        XCTAssertEqual(AchievementCatalog.chapterIDs.count, 15)
        XCTAssertEqual(AchievementCatalog.worldIDs.count, 3)
        XCTAssertEqual(AchievementCatalog.milestoneIDs.count, 5)

        XCTAssertEqual(Set(AchievementCatalog.chapterIDs).count, 15)
        XCTAssertEqual(Set(AchievementCatalog.worldIDs).count, 3)
        XCTAssertEqual(Set(AchievementCatalog.milestoneIDs).count, 5)

        XCTAssertEqual(AchievementCatalog.chapterIDs.first, "chapter_p1_1")
        XCTAssertEqual(AchievementCatalog.chapterIDs.last, "chapter_p3_5")
        XCTAssertEqual(
            AchievementCatalog.worldIDs,
            ["world_p1", "world_p2", "world_p3"]
        )
        XCTAssertEqual(
            AchievementCatalog.milestoneIDs,
            ["levels_10", "levels_50", "levels_100", "levels_150", "words_450"]
        )

        XCTAssertEqual(
            AchievementCatalog.all.prefix(15).map(\.id),
            AchievementCatalog.chapterIDs,
            "Chapters come first, in world/chapter order."
        )
        XCTAssertEqual(
            AchievementCatalog.all.dropFirst(15).prefix(3).map(\.id),
            AchievementCatalog.worldIDs,
            "Worlds follow the chapters."
        )
        XCTAssertEqual(
            AchievementCatalog.all.suffix(5).map(\.id),
            AchievementCatalog.milestoneIDs,
            "Milestones come last."
        )
    }

    // MARK: - Points

    func testThePointTableIsExact() {
        for id in AchievementCatalog.chapterIDs {
            XCTAssertEqual(
                AchievementCatalog.achievement(id: id)?.points,
                10,
                "\(id) is a 10-point chapter completion."
            )
        }
        for id in AchievementCatalog.worldIDs {
            XCTAssertEqual(
                AchievementCatalog.achievement(id: id)?.points,
                50,
                "\(id) is a 50-point world completion."
            )
        }

        let milestonePoints = [
            "levels_10": 10,
            "levels_50": 25,
            "levels_100": 50,
            "levels_150": 75,
            "words_450": 100
        ]
        for (id, points) in milestonePoints {
            XCTAssertEqual(
                AchievementCatalog.achievement(id: id)?.points,
                points,
                "\(id) has its spec point value."
            )
        }

        XCTAssertEqual(
            AchievementCatalog.all.reduce(0) { $0 + $1.points },
            560,
            "150 chapter points + 150 world points + 260 milestone points."
        )
    }

    // MARK: - Lookups and keys

    func testChapterAndWorldLookupsAreExact() {
        let chapter = AchievementCatalog.chapter(world: .p2, chapter: 4)
        XCTAssertEqual(chapter.id, "chapter_p2_4")
        XCTAssertEqual(chapter.points, 10)
        XCTAssertEqual(chapter.titleKey, "achievement.chapter_p2_4.title")
        XCTAssertEqual(chapter.descriptionKey, "achievement.chapter_p2_4.description")
        XCTAssertEqual(chapter.imageName, "chapter_p2_4.png")

        let world = AchievementCatalog.world(.p3)
        XCTAssertEqual(world.id, "world_p3")
        XCTAssertEqual(world.points, 50)
        XCTAssertEqual(world.titleKey, "achievement.world_p3.title")
        XCTAssertEqual(world.descriptionKey, "achievement.world_p3.description")
        XCTAssertEqual(world.imageName, "world_p3.png")

        XCTAssertNil(AchievementCatalog.achievement(id: "chapter_p4_1"))
        XCTAssertNil(AchievementCatalog.achievement(id: ""))
    }

    func testEveryAchievementHasStableKeysAndEnglishCopy() {
        for achievement in AchievementCatalog.all {
            XCTAssertEqual(
                achievement.titleKey,
                "achievement.\(achievement.id).title",
                "Title keys are stable and derived from the id."
            )
            XCTAssertEqual(
                achievement.descriptionKey,
                "achievement.\(achievement.id).description",
                "Description keys are stable and derived from the id."
            )
            XCTAssertEqual(
                achievement.imageName,
                "\(achievement.id).png",
                "The image name is the id plus .png."
            )
            XCTAssertFalse(achievement.englishTitle.isEmpty)
            XCTAssertFalse(achievement.englishDescription.isEmpty)
        }

        XCTAssertEqual(
            AchievementCatalog.chapter(world: .p1, chapter: 1).englishTitle,
            "Home & Garden"
        )
        XCTAssertEqual(
            AchievementCatalog.world(.p3).englishTitle,
            "World 3 complete"
        )
        XCTAssertEqual(
            AchievementCatalog.milestones(levelsCleared: 10, wordsCompleted: 0)
                .first?.englishTitle,
            "First ten levels"
        )
    }

    // MARK: - Milestones

    func testMilestonesFireAtTheirThresholds() {
        XCTAssertEqual(
            AchievementCatalog.milestones(levelsCleared: 9, wordsCompleted: 449)
                .map(\.id),
            []
        )
        XCTAssertEqual(
            AchievementCatalog.milestones(levelsCleared: 10, wordsCompleted: 0)
                .map(\.id),
            ["levels_10"]
        )
        XCTAssertEqual(
            AchievementCatalog.milestones(levelsCleared: 49, wordsCompleted: 0)
                .map(\.id),
            ["levels_10"],
            "A milestone fires once at its threshold, not again on the way up."
        )
        XCTAssertEqual(
            AchievementCatalog.milestones(levelsCleared: 50, wordsCompleted: 0)
                .map(\.id),
            ["levels_10", "levels_50"]
        )
        XCTAssertEqual(
            AchievementCatalog.milestones(levelsCleared: 99, wordsCompleted: 0)
                .map(\.id),
            ["levels_10", "levels_50"]
        )
        XCTAssertEqual(
            AchievementCatalog.milestones(levelsCleared: 100, wordsCompleted: 0)
                .map(\.id),
            ["levels_10", "levels_50", "levels_100"]
        )
        XCTAssertEqual(
            AchievementCatalog.milestones(levelsCleared: 149, wordsCompleted: 0)
                .map(\.id),
            ["levels_10", "levels_50", "levels_100"]
        )
        XCTAssertEqual(
            AchievementCatalog.milestones(levelsCleared: 150, wordsCompleted: 0)
                .map(\.id),
            ["levels_10", "levels_50", "levels_100", "levels_150"]
        )
        XCTAssertEqual(
            AchievementCatalog.milestones(levelsCleared: 0, wordsCompleted: 450)
                .map(\.id),
            ["words_450"]
        )
        XCTAssertEqual(
            AchievementCatalog.milestones(levelsCleared: 150, wordsCompleted: 450)
                .map(\.id),
            ["levels_10", "levels_50", "levels_100", "levels_150", "words_450"]
        )
    }

    // MARK: - Progress snapshots

    func testChaptersAndWorldsUnlockInAnyLanguage() {
        let progress = AchievementProgress(
            clearedLevels: [
                .en: [.p1: 50],
                .it: [.p2: 10]
            ],
            wordsCompleted: [:]
        )

        let ids = Set(AchievementCatalog.unlocked(for: progress).map(\.id))

        for chapter in 1...5 {
            XCTAssertTrue(
                ids.contains("chapter_p1_\(chapter)"),
                "English finished world 1, so every p1 chapter is earned."
            )
        }
        XCTAssertTrue(ids.contains("world_p1"))
        XCTAssertTrue(
            ids.contains("chapter_p2_1"),
            "Italian's first world-2 chapter unlocks in any language."
        )
        XCTAssertFalse(
            ids.contains("chapter_p2_2"),
            "Italian has only ten world-2 levels cleared."
        )
        XCTAssertFalse(ids.contains("world_p2"))
    }

    func testBestSingleLanguageTotalsDriveTheLevelMilestones() {
        // Each language is below 50 levels; their combined 50 must not count.
        let split = AchievementProgress(
            clearedLevels: [
                .en: [.p1: 30],
                .it: [.p1: 20]
            ],
            wordsCompleted: [.en: 200, .it: 150]
        )
        let splitIDs = Set(AchievementCatalog.unlocked(for: split).map(\.id))
        XCTAssertTrue(splitIDs.contains("levels_10"))
        XCTAssertFalse(
            splitIDs.contains("levels_50"),
            "Milestones use the best single-language total, not a cross-language sum."
        )
        XCTAssertFalse(splitIDs.contains("words_450"))

        let best = AchievementProgress(
            clearedLevels: [
                .en: [.p1: 50, .p2: 40],
                .it: [.p1: 25]
            ],
            wordsCompleted: [.en: 450, .it: 100]
        )
        let bestIDs = Set(AchievementCatalog.unlocked(for: best).map(\.id))
        XCTAssertTrue(bestIDs.contains("levels_50"))
        XCTAssertTrue(bestIDs.contains("words_450"))
        XCTAssertTrue(bestIDs.contains("world_p1"))
        XCTAssertFalse(bestIDs.contains("world_p2"))
    }

    func testUnlockedAchievementsAreUniqueAndInCatalogOrder() {
        let progress = AchievementProgress(
            clearedLevels: [
                .en: [.p1: 50, .p2: 50, .p3: 50]
            ],
            wordsCompleted: [.en: 450]
        )
        let unlocked = AchievementCatalog.unlocked(for: progress)

        XCTAssertEqual(unlocked.count, 23)
        XCTAssertEqual(Set(unlocked.map(\.id)).count, unlocked.count)
        XCTAssertEqual(unlocked.map(\.id), AchievementCatalog.all.map(\.id))
    }

    func testAProgressSnapshotClampsBadTotals() {
        let progress = AchievementProgress(
            clearedLevels: [
                .en: [.p1: 999, .p2: -4]
            ],
            wordsCompleted: [.en: -1]
        )
        XCTAssertEqual(progress.cleared(in: .p2, language: .en), 0)
        XCTAssertEqual(progress.cleared(in: .p1, language: .en), 50)
        XCTAssertEqual(progress.bestLevelsCleared, 50)
        XCTAssertEqual(progress.bestWordsCompleted, 0)
    }
}
