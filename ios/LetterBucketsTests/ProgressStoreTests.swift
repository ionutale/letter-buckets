import XCTest
@testable import LetterBuckets

/// The save schema, per world and per language. Every test gets its own
/// `UserDefaults` suite so the simulator's real save is never touched.
@MainActor
final class ProgressStoreTests: XCTestCase {
    // MARK: - Harness

    private struct Harness {
        let suite: String
        let defaults: UserDefaults
        let key: String

        @MainActor
        func makeStore() -> ProgressStore {
            ProgressStore(defaults: defaults, key: key)
        }

        func writeRaw(_ raw: String) {
            defaults.set(Data(raw.utf8), forKey: key)
        }

        func readRaw() throws -> SaveData {
            let data = try XCTUnwrap(defaults.data(forKey: key))
            return try JSONDecoder().decode(SaveData.self, from: data)
        }

        func cleanUp() {
            defaults.removePersistentDomain(forName: suite)
        }
    }

    private func makeHarness() -> Harness {
        let suite = "letter-buckets.tests.\(UUID().uuidString)"
        let defaults = try! XCTUnwrap(UserDefaults(suiteName: suite))
        defaults.removePersistentDomain(forName: suite)
        return Harness(suite: suite, defaults: defaults, key: "letter-buckets.tests.save")
    }

    private func world(
        _ store: ProgressStore,
        _ world: WorldID = .p1,
        _ language: AppLanguage = .en
    ) -> WorldProgress {
        store.worldProgress(world: world, language: language)
    }

    private func completeLevel(
        _ store: ProgressStore,
        level: Int,
        firstTryWords: Set<Int> = [0, 1, 2],
        hinted: Bool = false,
        world: WorldID = .p1,
        language: AppLanguage = .en
    ) {
        if hinted {
            XCTAssertTrue(
                store.spendHint(mode: .medium, level: level, world: world, language: language)
            )
        }
        for index in [0, 1, 2] {
            store.markWordComplete(
                level: level,
                wordIndex: index,
                firstTry: firstTryWords.contains(index),
                world: world,
                language: language
            )
        }
    }

    // MARK: - Defaults

    func testDefaults() {
        let harness = makeHarness()
        defer { harness.cleanUp() }
        let store = harness.makeStore()

        XCTAssertEqual(store.data.version, 1)
        XCTAssertEqual(store.settings.language, AppLanguage.systemDefault())
        XCTAssertEqual(store.settings.mode, .easy)
        XCTAssertFalse(store.settings.muted)
        XCTAssertEqual(store.settings.volumes, Volumes(music: 1, voice: 1, sfx: 1))
        XCTAssertEqual(store.settings.activeWorld, .p1)
        XCTAssertEqual(store.settings.voice, "narratrice")
        XCTAssertTrue(store.settings.coachSteps.isEmpty)

        XCTAssertEqual(store.data.locales.count, AppLanguage.allCases.count)
        for language in AppLanguage.allCases {
            let progress = store.progress(language: language)
            XCTAssertEqual(
                Set(progress.worlds.keys),
                Set(WorldID.allCases.map(\.rawValue)),
                "\(language.rawValue) worlds"
            )
            for world in WorldID.allCases {
                let worldProgress = progress[world]
                XCTAssertEqual(worldProgress.clearedThrough, 0)
                XCTAssertTrue(worldProgress.levelWords.isEmpty)
                XCTAssertTrue(worldProgress.unlocked.isEmpty)
                XCTAssertTrue(worldProgress.chapterStamps.isEmpty)
                XCTAssertTrue(worldProgress.cleanLevels.isEmpty)
                XCTAssertTrue(worldProgress.noHelpLevels.isEmpty)
                XCTAssertTrue(worldProgress.hintUsage.isEmpty)
                XCTAssertTrue(worldProgress.wordMistakes.isEmpty)
                XCTAssertTrue(worldProgress.hintedLevels.isEmpty)
                XCTAssertEqual(worldProgress.metrics, Metrics())
            }
        }
    }

    // MARK: - Levels, worlds and languages

    func testCurrentLevelFollowsClearedThrough() {
        let harness = makeHarness()
        defer { harness.cleanUp() }
        let store = harness.makeStore()

        XCTAssertEqual(store.currentLevel(world: .p1, language: .en), 1)
        XCTAssertTrue(store.isLevelOpen(1, world: .p1, language: .en))
        XCTAssertFalse(store.isLevelOpen(2, world: .p1, language: .en))

        completeLevel(store, level: 1)

        XCTAssertEqual(world(store).clearedThrough, 1)
        XCTAssertEqual(store.currentLevel(world: .p1, language: .en), 2)
        XCTAssertTrue(store.isLevelOpen(2, world: .p1, language: .en))
        XCTAssertFalse(store.isLevelOpen(3, world: .p1, language: .en))

        store.markLevelComplete(level: 50, world: .p1, language: .en)
        XCTAssertEqual(store.currentLevel(world: .p1, language: .en), 50)
    }

    func testProgressIsIsolatedPerWorldAndLanguage() {
        let harness = makeHarness()
        defer { harness.cleanUp() }
        let store = harness.makeStore()

        completeLevel(store, level: 1, world: .p1, language: .en)

        XCTAssertEqual(store.currentLevel(world: .p1, language: .en), 2)
        XCTAssertEqual(store.currentLevel(world: .p2, language: .en), 1)
        XCTAssertEqual(store.currentLevel(world: .p3, language: .en), 1)
        XCTAssertEqual(store.currentLevel(world: .p1, language: .ro), 1)

        XCTAssertEqual(world(store, .p1, .en).levelWords[1], [0, 1, 2])
        XCTAssertNil(world(store, .p2, .en).levelWords[1])
        XCTAssertNil(world(store, .p1, .ro).levelWords[1])
        XCTAssertEqual(world(store, .p1, .en).metrics.wordsCompleted, 3)
        XCTAssertEqual(world(store, .p1, .ro).metrics.wordsCompleted, 0)
    }

    func testWorldsUnlockInOrderPerLanguage() {
        let harness = makeHarness()
        defer { harness.cleanUp() }
        let store = harness.makeStore()

        XCTAssertTrue(store.isWorldUnlocked(.p1, language: .en))
        XCTAssertFalse(store.isWorldUnlocked(.p2, language: .en))
        XCTAssertFalse(store.isWorldUnlocked(.p3, language: .en))

        store.markLevelComplete(level: 50, world: .p1, language: .en)
        XCTAssertTrue(store.isWorldUnlocked(.p2, language: .en))
        XCTAssertFalse(store.isWorldUnlocked(.p3, language: .en))

        // Another language keeps its own unlock ladder.
        XCTAssertFalse(store.isWorldUnlocked(.p2, language: .ro))

        store.markLevelComplete(level: 50, world: .p2, language: .en)
        XCTAssertTrue(store.isWorldUnlocked(.p3, language: .en))
        XCTAssertFalse(store.isWorldUnlocked(.p3, language: .ro))
    }

    func testMarkingAnEarlierLevelKeepsTheFrontier() {
        let harness = makeHarness()
        defer { harness.cleanUp() }
        let store = harness.makeStore()

        store.markLevelComplete(level: 10, world: .p1, language: .en)
        store.markLevelComplete(level: 5, world: .p1, language: .en)

        let progress = world(store)
        XCTAssertEqual(progress.clearedThrough, 10)
        XCTAssertEqual(progress.chapterStamps, [1])
        XCTAssertEqual(store.currentLevel(world: .p1, language: .en), 11)
    }

    // MARK: - Words and metrics

    func testCompletingThreeWordsClearsTheLevel() {
        let harness = makeHarness()
        defer { harness.cleanUp() }
        let store = harness.makeStore()

        store.markWordComplete(level: 1, wordIndex: 0, language: .en)
        store.markWordComplete(level: 1, wordIndex: 1, language: .en)

        XCTAssertEqual(world(store).levelWords[1], [0, 1])
        XCTAssertEqual(world(store).clearedThrough, 0)
        XCTAssertEqual(store.currentLevel(world: .p1, language: .en), 1)

        store.markWordComplete(level: 1, wordIndex: 2, language: .en)

        XCTAssertEqual(world(store).levelWords[1], [0, 1, 2])
        XCTAssertEqual(world(store).clearedThrough, 1)
        XCTAssertEqual(store.currentLevel(world: .p1, language: .en), 2)
    }

    func testOnlyTheFirstPermanentCompletionCountsWordTotals() {
        let harness = makeHarness()
        defer { harness.cleanUp() }
        let store = harness.makeStore()

        store.markWordComplete(level: 1, wordIndex: 0, firstTry: true, language: .en)
        store.markWordComplete(level: 1, wordIndex: 0, firstTry: false, language: .en)

        let progress = world(store)
        XCTAssertEqual(progress.metrics.wordsCompleted, 1)
        XCTAssertEqual(progress.metrics.wordsFirstTry, 1)
        XCTAssertEqual(progress.metrics.wordsWithMistakes, 0)
        XCTAssertEqual(progress.unlocked["1:0"], true)
        XCTAssertEqual(progress.levelWords[1], [0])
    }

    func testReplayAfterPlayAgainKeepsTotalsButStillCountsAttempts() {
        let harness = makeHarness()
        defer { harness.cleanUp() }
        let store = harness.makeStore()

        completeLevel(store, level: 1)
        store.playAgain(level: 1, world: .p1, language: .en)
        store.recordAttempt(level: 1, wordIndex: 0, correct: false, language: .en)
        store.markWordComplete(level: 1, wordIndex: 0, firstTry: false, language: .en)
        store.markWordComplete(level: 1, wordIndex: 1, firstTry: true, language: .en)
        store.markWordComplete(level: 1, wordIndex: 2, firstTry: true, language: .en)

        let progress = world(store)
        XCTAssertEqual(progress.metrics.wordsCompleted, 3)
        XCTAssertEqual(progress.metrics.wordsFirstTry, 3)
        XCTAssertEqual(progress.metrics.wordsWithMistakes, 0)
        XCTAssertEqual(progress.metrics.wrongPlacements, 1)
        XCTAssertEqual(progress.levelWords[1], [0, 1, 2])
        XCTAssertEqual(progress.clearedThrough, 1)
    }

    func testWordCompletionIgnoresLockedLevelsAndBadWordIndices() {
        let harness = makeHarness()
        defer { harness.cleanUp() }
        let store = harness.makeStore()

        store.markWordComplete(level: 2, wordIndex: 0, language: .en)
        store.markWordComplete(level: 1, wordIndex: 3, language: .en)

        let progress = world(store)
        XCTAssertTrue(progress.levelWords.isEmpty)
        XCTAssertEqual(progress.metrics.wordsCompleted, 0)
    }

    func testAttemptsAreCountedPerChapter() {
        let harness = makeHarness()
        defer { harness.cleanUp() }
        let store = harness.makeStore()

        store.recordAttempt(level: 1, wordIndex: 0, correct: true, language: .en)
        store.recordAttempt(level: 1, wordIndex: 1, correct: false, language: .en)
        store.recordAttempt(level: 11, wordIndex: 0, correct: true, language: .en)
        store.recordAttempt(level: 0, wordIndex: 0, correct: true, language: .en)
        store.recordAttempt(level: 51, wordIndex: 0, correct: true, language: .en)
        store.recordAttempt(level: 12, wordIndex: 9, correct: true, language: .en)

        let progress = world(store)
        XCTAssertEqual(progress.metrics.correctPlacements, 2)
        XCTAssertEqual(progress.metrics.wrongPlacements, 1)
        XCTAssertEqual(progress.metrics.chapters[1]?.correctPlacements, 1)
        XCTAssertEqual(progress.metrics.chapters[1]?.wrongPlacements, 1)
        XCTAssertEqual(progress.metrics.chapters[2]?.correctPlacements, 1)
        XCTAssertEqual(progress.metrics.chapters[2]?.wrongPlacements, 0)
    }

    func testWordMistakesPersistForReentry() {
        let harness = makeHarness()
        defer { harness.cleanUp() }
        let store = harness.makeStore()

        store.recordAttempt(level: 1, wordIndex: 0, correct: false, language: .en)
        store.recordAttempt(level: 1, wordIndex: 0, correct: false, language: .en)
        store.recordAttempt(level: 1, wordIndex: 0, correct: true, language: .en)

        XCTAssertEqual(world(store).wordMistakes["1:0"], 2)

        let reloaded = harness.makeStore()
        XCTAssertEqual(world(reloaded).wordMistakes["1:0"], 2)
    }

    // MARK: - Marks and badges

    func testFirstTryAndNoHelpMarksNeedEveryWordAndNoManualHint() {
        let harness = makeHarness()
        defer { harness.cleanUp() }
        let store = harness.makeStore()

        completeLevel(store, level: 1)
        completeLevel(store, level: 2, firstTryWords: [0, 1])
        completeLevel(store, level: 3, hinted: true)

        let progress = world(store)
        XCTAssertEqual(progress.cleanLevels, [1, 3])
        XCTAssertEqual(progress.noHelpLevels, [1, 2])
        XCTAssertTrue(progress.hintedLevels.contains(3))
    }

    func testChapterStampsAtEveryTenthLevel() {
        let harness = makeHarness()
        defer { harness.cleanUp() }
        let store = harness.makeStore()

        store.markLevelComplete(level: 5, language: .en)
        XCTAssertEqual(world(store).chapterStamps, [])

        for level in stride(from: 10, through: 50, by: 10) {
            store.markLevelComplete(level: level, language: .en)
        }
        XCTAssertEqual(world(store).chapterStamps, [1, 2, 3, 4, 5])
    }

    func testBadgesDeriveFromStampsAndLevelMarks() {
        let harness = makeHarness()
        defer { harness.cleanUp() }
        let store = harness.makeStore()

        XCTAssertEqual(store.badges(chapter: 1, world: .p1, language: .en), [])
        XCTAssertEqual(store.badges(chapter: 0, world: .p1, language: .en), [])
        XCTAssertEqual(store.badges(chapter: 6, world: .p1, language: .en), [])

        store.markLevelComplete(level: 10, language: .en)
        XCTAssertEqual(store.badges(chapter: 1, world: .p1, language: .en), [.star])

        for level in 1...10 {
            completeLevel(store, level: level)
        }

        XCTAssertEqual(
            store.badges(chapter: 1, world: .p1, language: .en),
            [.star, .firstTry, .noHints, .helpFree]
        )
        XCTAssertEqual(
            store.newlyEarnedBadges(before: [], after: [.firstTry, .star]),
            [.star, .firstTry]
        )
        XCTAssertEqual(store.newlyEarnedBadges(before: [.star], after: [.star]), [])
        XCTAssertEqual(
            store.newlyEarnedBadges(before: [.star], after: [.star, .noHints]),
            [.noHints]
        )
    }

    func testStickersFollowClearedThrough() {
        let harness = makeHarness()
        defer { harness.cleanUp() }
        let store = harness.makeStore()

        XCTAssertEqual(store.stickerLevels(world: .p1, language: .en), [])

        store.markLevelComplete(level: 3, language: .en)
        XCTAssertEqual(store.stickerLevels(world: .p1, language: .en), [1, 2, 3])
        XCTAssertEqual(store.stickerLevels(world: .p2, language: .en), [])
    }

    // MARK: - Hint budgets

    func testEasyModeIsUnlimitedAndRecordsNoUsage() {
        let harness = makeHarness()
        defer { harness.cleanUp() }
        let store = harness.makeStore()

        XCTAssertEqual(
            store.hintsRemaining(mode: .easy, level: 1, language: .en),
            Int.max
        )
        for _ in 0..<40 {
            XCTAssertTrue(store.spendHint(mode: .easy, level: 1, language: .en))
        }

        XCTAssertEqual(store.hintsUsed(mode: .easy, level: 1, language: .en), 0)
        XCTAssertEqual(world(store).hintUsage, [:])
        XCTAssertTrue(world(store).hintedLevels.contains(1))
    }

    func testMediumAndHardBudgetsArePerModeAndChapter() {
        let harness = makeHarness()
        defer { harness.cleanUp() }
        let store = harness.makeStore()

        for _ in 0..<15 {
            XCTAssertTrue(store.spendHint(mode: .medium, level: 1, language: .en))
        }
        XCTAssertFalse(store.spendHint(mode: .medium, level: 1, language: .en))
        XCTAssertEqual(store.hintsRemaining(mode: .medium, level: 1, language: .en), 0)
        // Level 11 starts chapter 2, with a fresh reserve.
        XCTAssertEqual(store.hintsRemaining(mode: .medium, level: 11, language: .en), 15)

        for _ in 0..<5 {
            XCTAssertTrue(store.spendHint(mode: .hard, level: 10, language: .en))
        }
        XCTAssertFalse(store.spendHint(mode: .hard, level: 10, language: .en))
        XCTAssertEqual(store.hintsRemaining(mode: .hard, level: 5, language: .en), 0)
        // Hard and medium are separate reserves.
        XCTAssertEqual(store.hintsRemaining(mode: .easy, level: 10, language: .en), Int.max)
    }

    func testHintSpendIsPerLanguageAndSurvivesReplay() {
        let harness = makeHarness()
        defer { harness.cleanUp() }
        let store = harness.makeStore()

        store.spendHint(mode: .medium, level: 1, language: .en)
        XCTAssertEqual(store.hintsRemaining(mode: .medium, level: 1, language: .en), 14)
        XCTAssertEqual(store.hintsRemaining(mode: .medium, level: 1, language: .ro), 15)

        store.playAgain(level: 1, language: .en)
        store.markLevelComplete(level: 1, language: .en)
        XCTAssertEqual(store.hintsRemaining(mode: .medium, level: 1, language: .en), 14)
    }

    func testAManualHintMarksTheLevelAsHelped() {
        let harness = makeHarness()
        defer { harness.cleanUp() }
        let store = harness.makeStore()

        store.spendHint(mode: .medium, level: 1, language: .en)
        completeLevel(store, level: 1)
        completeLevel(store, level: 2)

        let progress = world(store)
        XCTAssertTrue(progress.hintedLevels.contains(1))
        XCTAssertFalse(progress.noHelpLevels.contains(1))
        XCTAssertTrue(progress.noHelpLevels.contains(2))

        store.markHintUsed(level: 3, language: .en)
        XCTAssertTrue(world(store).hintedLevels.contains(3))
    }

    // MARK: - Play again and reset

    func testPlayAgainClearsOnlyThatLevelsWordsAndEvidence() {
        let harness = makeHarness()
        defer { harness.cleanUp() }
        let store = harness.makeStore()

        completeLevel(store, level: 1)
        store.markLevelComplete(level: 10, language: .en)
        store.recordAttempt(level: 1, wordIndex: 0, correct: false, language: .en)
        store.markHintUsed(level: 1, language: .en)

        let before = world(store)
        XCTAssertEqual(before.clearedThrough, 10)
        XCTAssertEqual(before.cleanLevels, [1])
        XCTAssertEqual(before.noHelpLevels, [1])
        XCTAssertTrue(before.hintedLevels.contains(1))
        XCTAssertEqual(before.wordMistakes["1:0"], 1)

        store.playAgain(level: 1, world: .p1, language: .en)

        let after = world(store)
        XCTAssertNil(after.levelWords[1])
        XCTAssertFalse(after.wordMistakes.keys.contains { $0 == "1:0" })
        XCTAssertFalse(after.hintedLevels.contains(1))
        XCTAssertEqual(after.clearedThrough, 10)
        XCTAssertEqual(after.chapterStamps, [1])
        XCTAssertEqual(after.cleanLevels, [1])
        XCTAssertEqual(after.noHelpLevels, [1])
        XCTAssertEqual(after.unlocked, before.unlocked)
        XCTAssertEqual(after.metrics.wordsCompleted, 3)

        let reloaded = harness.makeStore()
        XCTAssertNil(world(reloaded).levelWords[1])
    }

    func testResetClearsOnlyTheActiveLanguageAndKeepsThePreferences() {
        let harness = makeHarness()
        defer { harness.cleanUp() }
        let store = harness.makeStore()

        store.setLanguage(.en)
        store.setMode(.medium)
        store.setMuted(true)
        store.setVolumes(Volumes(music: 0.4, voice: 0.5, sfx: 0.6))
        store.setActiveWorld(.p2)
        store.setCoachStepsDone(CoachStep.all)

        completeLevel(store, level: 1, world: .p1, language: .en)
        completeLevel(store, level: 1, world: .p2, language: .en)
        store.spendHint(mode: .medium, level: 1, world: .p1, language: .en)
        completeLevel(store, level: 1, world: .p1, language: .ro)

        store.reset()

        let english = store.progress(language: .en)
        for world in WorldID.allCases {
            XCTAssertEqual(english[world].clearedThrough, 0)
            XCTAssertTrue(english[world].levelWords.isEmpty)
            XCTAssertTrue(english[world].hintUsage.isEmpty)
            XCTAssertTrue(english[world].hintedLevels.isEmpty)
        }
        XCTAssertEqual(store.progress(language: .ro)[.p1].clearedThrough, 1)

        let settings = store.settings
        XCTAssertEqual(settings.language, .en)
        XCTAssertEqual(settings.mode, .medium)
        XCTAssertTrue(settings.muted)
        XCTAssertEqual(settings.volumes, Volumes(music: 0.4, voice: 0.5, sfx: 0.6))
        // Worlds 2–3 are locked again, so reset returns to world 1.
        XCTAssertEqual(settings.activeWorld, .p1)
        // Reset starts the coach marks again, as a fresh child would see them.
        XCTAssertTrue(settings.coachSteps.isEmpty)
    }

    // MARK: - Persistence and sanitising

    func testSettingsPersistAcrossStoreInstances() {
        let harness = makeHarness()
        defer { harness.cleanUp() }
        let store = harness.makeStore()

        store.setLanguage(.it)
        store.setMode(.hard)
        store.setMuted(true)
        store.setVolumes(Volumes(music: 0.2, voice: 0.8, sfx: 0.6))
        store.setActiveWorld(.p3)
        store.setVoice("marco")
        store.setCoachStepsDone(CoachStep.all)

        let reloaded = harness.makeStore()
        XCTAssertEqual(reloaded.settings, store.settings)
    }

    /// The two coach cards stand alone: a child who dismisses the bucket card
    /// must still see the panel card, and the split must survive a relaunch.
    func testCoachStepsPersistIndependently() {
        let harness = makeHarness()
        defer { harness.cleanUp() }
        let store = harness.makeStore()

        store.setCoachStepDone(.bucket, true)

        let reloaded = harness.makeStore()
        XCTAssertEqual(reloaded.settings.coachSteps, [.bucket])
        XCTAssertTrue(reloaded.settings.coachSteps.contains(.bucket))
        XCTAssertFalse(reloaded.settings.coachSteps.contains(.panel))

        reloaded.setCoachStepDone(.panel, true)
        XCTAssertEqual(reloaded.settings.coachSteps, CoachStep.all)
    }

    /// A save from before the split has one `coachDone` flag. A true flag must
    /// migrate to both steps so the coach never reappears for that child.
    func testLegacyCoachDoneMigratesToBothCoachSteps() throws {
        let harness = makeHarness()
        defer { harness.cleanUp() }

        harness.writeRaw(#"{"version":1,"settings":{"coachDone":true},"locales":{}}"#)

        let store = harness.makeStore()
        XCTAssertEqual(store.settings.coachSteps, CoachStep.all)

        store.save()
        XCTAssertEqual(try harness.readRaw().settings.coachSteps, CoachStep.all)
    }

    /// A save with the split key and a stale legacy flag trusts the split key;
    /// otherwise a half-dismissed coach would silently jump to fully done.
    func testCoachStepsKeyWinsOverTheLegacyFlag() {
        let harness = makeHarness()
        defer { harness.cleanUp() }

        harness.writeRaw(
            #"{"version":1,"settings":{"coachDone":true,"coachSteps":["bucket"]},"locales":{}}"#
        )

        let store = harness.makeStore()
        XCTAssertEqual(store.settings.coachSteps, [.bucket])
    }

    /// An old save whose flag is false still sees both cards, in sequence.
    func testLegacyFalseCoachDoneLeavesBothStepsPending() {
        let harness = makeHarness()
        defer { harness.cleanUp() }

        harness.writeRaw(#"{"version":1,"settings":{"coachDone":false},"locales":{}}"#)

        XCTAssertTrue(harness.makeStore().settings.coachSteps.isEmpty)
    }

    func testCorruptJSONFallsBackToDefaultsWithoutCrashing() {
        let harness = makeHarness()
        defer { harness.cleanUp() }

        harness.writeRaw("not json")
        var store = harness.makeStore()
        XCTAssertEqual(store.data, SaveData.makeDefault())
        XCTAssertEqual(store.currentLevel(world: .p1, language: .en), 1)

        harness.writeRaw(#"{"version":99,"settings":{"muted":true}}"#)
        store = harness.makeStore()
        XCTAssertEqual(store.data, SaveData.makeDefault())
        XCTAssertFalse(store.settings.muted)
    }

    func testCorruptLocaleFallsBackWithoutLosingOtherLocales() {
        let harness = makeHarness()
        defer { harness.cleanUp() }

        harness.writeRaw(
            #"{"version":1,"settings":{},"locales":{"en":"garbage","ro":{"worlds":{"p1":{"clearedThrough":7}}}}}"#
        )
        let store = harness.makeStore()

        XCTAssertEqual(store.progress(language: .en)[.p1].clearedThrough, 0)
        XCTAssertEqual(store.progress(language: .ro)[.p1].clearedThrough, 7)
        XCTAssertEqual(store.progress(language: .ro)[.p2].clearedThrough, 0)
        XCTAssertEqual(store.data.locales.count, AppLanguage.allCases.count)
    }

    func testLoadClampsOutOfRangeValues() {
        let harness = makeHarness()
        defer { harness.cleanUp() }

        harness.writeRaw(
            """
            {
              "version": 1,
              "settings": {
                "language": "xx",
                "mode": "extreme",
                "muted": "yes",
                "volumes": {"music": 2, "voice": -1, "sfx": 0.4},
                "activeWorld": "p9",
                "voice": "someone-else",
                "coachDone": true
              },
              "locales": {
                "en": {
                  "worlds": {
                    "p1": {
                      "clearedThrough": 99,
                      "levelWords": {"1": [0, 9, 0], "01": [1], "51": [2], "bad": [1]},
                      "unlocked": {"1:0": true, "01:0": true, "9:02": true, "0:1": true, "51:0": true, "nope": true, "2:0": false},
                      "chapterStamps": [0, 1, 1, 9],
                      "cleanLevels": [3, 3, 0, 51, 12],
                      "noHelpLevels": "nope",
                      "hintUsage": {"medium:1": -4, "hard:2": "lots", "ultra:1": 2, "medium:9": 7, "medium:3": 4.8},
                      "wordMistakes": {"1:0": 3, "01:0": 2, "9:1": -1, "bad": 2, "2:9": 1},
                      "hintedLevels": [1, 1, 51, 12],
                      "metrics": {
                        "wordsCompleted": 10,
                        "wordsFirstTry": 9,
                        "wordsWithMistakes": 0,
                        "correctPlacements": -1,
                        "wrongPlacements": "x",
                        "chapters": {
                          "1": {"wordsCompleted": 2, "wordsFirstTry": 5},
                          "9": {"wordsCompleted": 3},
                          "nope": {"wordsCompleted": 4}
                        }
                      }
                    }
                  }
                }
              }
            }
            """
        )

        let store = harness.makeStore()
        let progress = world(store)

        XCTAssertEqual(store.settings.language, AppLanguage.systemDefault())
        XCTAssertEqual(store.settings.mode, .easy)
        XCTAssertFalse(store.settings.muted)
        XCTAssertEqual(store.settings.volumes, Volumes(music: 1, voice: 0, sfx: 0.4))
        XCTAssertEqual(store.settings.activeWorld, .p1)
        // Narrators are repaired by `AppModel` against the generated content;
        // the store preserves the stored id so that repair can see it.
        XCTAssertEqual(store.settings.voice, "someone-else")
        XCTAssertEqual(store.settings.coachSteps, CoachStep.all)

        XCTAssertEqual(progress.clearedThrough, 50)
        XCTAssertEqual(progress.levelWords, [1: [0, 1]])
        XCTAssertEqual(progress.unlocked, ["1:0": true, "9:2": true])
        XCTAssertEqual(progress.chapterStamps, [1])
        XCTAssertEqual(progress.cleanLevels, [3, 12])
        XCTAssertEqual(progress.noHelpLevels, [])
        XCTAssertEqual(
            progress.hintUsage,
            ["medium:1": 0, "hard:2": 0, "medium:3": 4]
        )
        XCTAssertEqual(progress.wordMistakes, ["1:0": 3, "9:1": 0])
        XCTAssertEqual(progress.hintedLevels, [1, 12])

        XCTAssertEqual(progress.metrics.wordsCompleted, 10)
        XCTAssertEqual(progress.metrics.wordsFirstTry, 9)
        XCTAssertEqual(progress.metrics.wordsWithMistakes, 0)
        XCTAssertEqual(progress.metrics.correctPlacements, 0)
        XCTAssertEqual(progress.metrics.wrongPlacements, 0)
        XCTAssertEqual(progress.metrics.chapters.count, 1)
        XCTAssertEqual(progress.metrics.chapters[1]?.wordsCompleted, 2)
        XCTAssertEqual(progress.metrics.chapters[1]?.wordsFirstTry, 2)
        XCTAssertEqual(progress.metrics.chapters[1]?.wordsWithMistakes, 0)
    }

    func testLoadDropsMarksBeyondTheFrontier() {
        let harness = makeHarness()
        defer { harness.cleanUp() }

        harness.writeRaw(
            """
            {"version":1,"locales":{"en":{"worlds":{"p1":{
              "clearedThrough":15,
              "cleanLevels":[3,12,20],
              "noHelpLevels":[5,16],
              "hintedLevels":[15,16,17],
              "chapterStamps":[1,2]
            }}}}}
            """
        )

        let store = harness.makeStore()
        let progress = world(store)

        XCTAssertEqual(progress.clearedThrough, 15)
        XCTAssertEqual(progress.cleanLevels, [3, 12])
        XCTAssertEqual(progress.noHelpLevels, [5])
        // Hints may be recorded for the level currently being played.
        XCTAssertEqual(progress.hintedLevels, [15, 16])
        XCTAssertEqual(progress.chapterStamps, [1])
    }

    func testCanonicalisesAliasedWordKeys() {
        let harness = makeHarness()
        defer { harness.cleanUp() }

        harness.writeRaw(
            """
            {"version":1,"locales":{"en":{"worlds":{"p1":{
              "clearedThrough":9,
              "unlocked":{"1:0":true,"01:0":true,"09:2":true,"9:2":true,"9:02":true,"2:0":false,"0:1":true,"51:0":true},
              "wordMistakes":{"01:0":2,"1:00":3,"9:02":1}
            }}}}}
            """
        )

        let store = harness.makeStore()
        let progress = world(store)

        XCTAssertEqual(progress.unlocked, ["1:0": true, "9:2": true])
        XCTAssertEqual(progress.wordMistakes, ["1:0": 3, "9:2": 1])
    }

    func testAZeroMistakeCountDoesNotBlockACleanLevel() {
        let harness = makeHarness()
        defer { harness.cleanUp() }

        harness.writeRaw(
            """
            {"version":1,"locales":{"en":{"worlds":{"p1":{
              "clearedThrough":1,
              "levelWords":{"1":[0,1,2]},
              "unlocked":{"1:0":true,"1:1":true,"1:2":true},
              "wordMistakes":{"1:0":0}
            }}}}}
            """
        )

        let store = harness.makeStore()
        XCTAssertEqual(world(store).wordMistakes["1:0"], 0)

        store.markLevelComplete(level: 1, language: .en)

        let progress = world(store)
        XCTAssertTrue(progress.cleanLevels.contains(1))
        XCTAssertTrue(progress.noHelpLevels.contains(1))
    }

    func testPartialWorldsGetDefaultsAndUnknownKeysAreDropped() {
        let harness = makeHarness()
        defer { harness.cleanUp() }

        harness.writeRaw(
            """
            {"version":1,"locales":{"en":{"worlds":{"p1":{"clearedThrough":2},"p9":{"clearedThrough":9}}}},"unknown":true}
            """
        )

        let store = harness.makeStore()
        let locale = store.progress(language: .en)

        XCTAssertEqual(Set(locale.worlds.keys), Set(WorldID.allCases.map(\.rawValue)))
        XCTAssertEqual(locale[.p1].clearedThrough, 2)
        XCTAssertEqual(locale[.p2].clearedThrough, 0)
        XCTAssertEqual(locale[.p3].clearedThrough, 0)
    }

    func testSaveWritesSanitizedData() throws {
        let harness = makeHarness()
        defer { harness.cleanUp() }

        var bad = SaveData.makeDefault(language: .en)
        bad.settings.mode = .easy
        bad.locales["en"]?.worlds["p1"]?.clearedThrough = 99
        bad.locales["en"]?.worlds["p1"]?.chapterStamps = [1, 9]

        let sanitized = SaveData.sanitized(bad)
        XCTAssertEqual(sanitized.locales["en"]?.worlds["p1"]?.clearedThrough, 50)
        // Stamp 9 is out of range, and only the first chapter is actually cleared.
        XCTAssertEqual(sanitized.locales["en"]?.worlds["p1"]?.chapterStamps, [1])

        harness.writeRaw(
            #"{"version":1,"locales":{"en":{"worlds":{"p1":{"clearedThrough":99}}}}}"#
        )
        let store = harness.makeStore()
        store.setMode(.hard)

        let saved = try harness.readRaw()
        XCTAssertEqual(saved.locales["en"]?.worlds["p1"]?.clearedThrough, 50)
        XCTAssertEqual(saved.settings.mode, .hard)
    }

    func testEverythingSurvivesAReload() {
        let harness = makeHarness()
        defer { harness.cleanUp() }
        let store = harness.makeStore()

        completeLevel(store, level: 1)
        store.markLevelComplete(level: 10, language: .en)
        completeLevel(store, level: 10)
        store.spendHint(mode: .medium, level: 11, language: .en)
        store.recordAttempt(level: 11, wordIndex: 0, correct: false, language: .en)
        store.setLanguage(.en)
        store.setMode(.medium)
        store.setVolumes(Volumes(music: 0.3, voice: 0.7, sfx: 0.5))

        let reloaded = harness.makeStore()
        XCTAssertEqual(reloaded.data, store.data)
        XCTAssertEqual(reloaded.badges(chapter: 1, world: .p1, language: .en), [.star])
        XCTAssertEqual(reloaded.stickerLevels(world: .p1, language: .en).count, 10)
    }
}
