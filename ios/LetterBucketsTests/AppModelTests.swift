import XCTest
@testable import LetterBuckets

/// The readiness gate between the home and the level map. A world that is
/// unlocked but whose pack is not on disk must open the preparation card; the
/// map is only ever entered with playable art.
@MainActor
final class AppModelTests: XCTestCase {
    private struct Harness {
        let model: AppModel
        let progress: ProgressStore
    }

    private struct Options {
        var language: AppLanguage = .en
        var activeWorld: WorldID = .p1
        var readyPack: PackLocation?
    }

    private func makeHarness(_ options: Options = Options()) throws -> Harness {
        let content = try ContentLoader.load(bundle: Bundle(for: ContentBundleAnchor.self))

        let suite = "letter-buckets.appmodel-tests.\(UUID().uuidString)"
        let defaults = try XCTUnwrap(UserDefaults(suiteName: suite))
        defaults.removePersistentDomain(forName: suite)
        let key = "letter-buckets.appmodel-tests.save"

        let packRoot = FileManager.default.temporaryDirectory
            .appendingPathComponent("LetterBucketsAppModelTests-\(UUID().uuidString)", isDirectory: true)
        try? FileManager.default.removeItem(at: packRoot)
        let store = PackStore(root: packRoot)
        if let pack = options.readyPack {
            try writeReadyPack(pack, version: content.version, to: store)
        }

        var save = SaveData.makeDefault(language: options.language)
        if options.activeWorld != .p1 {
            var locale = save[options.language]
            var worldOne = locale[.p1]
            worldOne.clearedThrough = ProgressRules.maxLevel
            locale[.p1] = worldOne
            save[options.language] = locale
            save.settings.activeWorld = options.activeWorld
        }
        defaults.set(try JSONEncoder().encode(save), forKey: key)
        let progress = ProgressStore(defaults: defaults, key: key)

        let downloads = DownloadManager(
            config: PackConfig(
                baseURL: PackConfig.liveBaseURL,
                expectedVersion: content.version
            ),
            client: NoNetworkPackClient(),
            store: store
        )
        let audio = AudioEngine(
            output: SilentAudioOutput(),
            voiceURL: { _, _, _ in nil }
        )
        let model = AppModel(
            content: content,
            progress: progress,
            audio: audio,
            downloads: downloads
        )

        addTeardownBlock {
            defaults.removePersistentDomain(forName: suite)
            try? FileManager.default.removeItem(at: packRoot)
        }
        return Harness(model: model, progress: progress)
    }

    /// Writes the smallest pack the readiness check accepts: one asset at the
    /// declared byte count and a same-scope manifest at the content version.
    /// Hashes are verified during download, not by readiness.
    private func writeReadyPack(
        _ pack: PackLocation,
        version: Int,
        to store: PackStore
    ) throws {
        let data = Data("\(pack.world.rawValue)-\(pack.language.rawValue)-plate".utf8)
        let file = PackFile(path: "plates/l01.webp", bytes: data.count, sha256: "")
        let manifest = PackManifest(
            version: version,
            world: pack.world.rawValue,
            language: pack.language.rawValue,
            voice: pack.voice,
            totalBytes: data.count,
            files: [file]
        )
        try store.write(data, to: file.path, in: pack)
        try store.writeManifest(manifest, for: pack)
    }

    func testWorldOneIsAlwaysReadyAndOpensTheMap() throws {
        let harness = try makeHarness()

        XCTAssertEqual(harness.model.availability(of: .p1), .ready)
        XCTAssertEqual(harness.model.route, .home)

        harness.model.openWorld(.p1)

        XCTAssertEqual(harness.model.activeWorld, .p1)
        XCTAssertEqual(harness.model.route, .levelMap)
        XCTAssertNil(harness.model.downloadCardWorld)
    }

    func testLockedWorldTapStaysOnTheHome() throws {
        let harness = try makeHarness()

        XCTAssertEqual(harness.model.availability(of: .p2), .locked)
        XCTAssertEqual(harness.model.availability(of: .p3), .locked)

        harness.model.openWorld(.p2)

        XCTAssertEqual(harness.model.route, .home)
        XCTAssertNil(harness.model.downloadCardWorld)
        XCTAssertEqual(harness.model.activeWorld, .p1)
    }

    func testUnlockedButUnreadyWorldOpensTheCardInsteadOfTheMap() throws {
        let harness = try makeHarness()

        for level in 1...ProgressRules.maxLevel {
            harness.progress.markLevelComplete(level: level, world: .p1, language: .en)
        }
        XCTAssertTrue(harness.progress.isWorldUnlocked(.p2, language: .en))
        XCTAssertEqual(harness.model.availability(of: .p2), .needsDownload)

        harness.model.openWorld(.p2)

        XCTAssertEqual(harness.model.downloadCardWorld, .p2)
        XCTAssertEqual(harness.model.route, .home, "An unready world must never open its map.")
        XCTAssertEqual(
            harness.model.activeWorld,
            .p1,
            "The cover keeps world 1's bundled art until world 2 is ready."
        )
    }

    /// The Levels shelf and Play share one gate. A narrator change can leave the
    /// active world's pack unready while its art is still selected, so the shelf
    /// must open the preparation card instead of a map over missing art.
    func testLevelsShelfOpensThePreparationCardWhenTheActivePackBecomesUnready() throws {
        let narratorPack = PackLocation(world: .p2, language: .it, voice: "narratrice")
        let harness = try makeHarness(
            Options(language: .it, activeWorld: .p2, readyPack: narratorPack)
        )

        XCTAssertEqual(harness.model.activeWorld, .p2)
        XCTAssertEqual(harness.model.availability(of: .p2), .ready)

        harness.model.setNarrator("chiara")
        XCTAssertEqual(harness.model.availability(of: .p2), .needsDownload)

        harness.model.openLevelMap()

        XCTAssertEqual(
            harness.model.route,
            .home,
            "The Levels shelf must not open a map over missing art."
        )
        XCTAssertEqual(harness.model.downloadCardWorld, .p2)
    }

    /// R32: the level screen owns its session. Any route that leaves the level
    /// — not only the level's own back action — must stop the voice and drop
    /// the session, so `session != nil` exactly while `.level` is active.
    func testLeavingTheLevelForSettingsOrTheMapClearsTheSession() throws {
        let harness = try makeHarness()
        harness.model.openLevelMap()
        harness.model.openLevel(1)

        XCTAssertEqual(harness.model.route, .level(world: .p1, level: 1))
        XCTAssertNotNil(harness.model.session, "Opening a level must create its session.")

        harness.model.openSettings()

        XCTAssertEqual(harness.model.route, .settings)
        XCTAssertNil(
            harness.model.session,
            "A route change away from the level must drop the session."
        )

        harness.model.openLevelMap()
        harness.model.openLevel(1)
        XCTAssertNotNil(harness.model.session)

        harness.model.goBack()

        XCTAssertEqual(harness.model.route, .levelMap)
        XCTAssertNil(harness.model.session, "Back from a level must drop the session.")
    }

    /// R33: back from a level is a map entry point like Play and the Levels
    /// shelf. A narrator change during the level can leave the active world's
    /// pack unready, so back must open the preparation card, not a map over
    /// missing art.
    func testLevelBackOpensThePreparationCardWhenThePackBecameUnready() throws {
        let narratorPack = PackLocation(world: .p2, language: .it, voice: "narratrice")
        let harness = try makeHarness(
            Options(language: .it, activeWorld: .p2, readyPack: narratorPack)
        )

        harness.model.openLevelMap()
        harness.model.openLevel(1)
        XCTAssertEqual(harness.model.route, .level(world: .p2, level: 1))
        XCTAssertNotNil(harness.model.session)

        harness.model.setNarrator("chiara")
        XCTAssertEqual(harness.model.availability(of: .p2), .needsDownload)

        harness.model.goBack()

        XCTAssertEqual(
            harness.model.route,
            .home,
            "Back from a level must not open a map over missing art."
        )
        XCTAssertEqual(harness.model.downloadCardWorld, .p2)
        XCTAssertNil(harness.model.session)
    }

    // MARK: - Completion next action

    func testNextLevelIsTheNextLevelInTheWorld() throws {
        let harness = try makeHarness()

        XCTAssertEqual(
            harness.model.nextAction(for: LevelCompleteState(world: .p1, level: 1)),
            .nextLevel(2)
        )
    }

    /// Level 50 of world 1 unlocks world 2. Without its pack the primary action
    /// must open the preparation card and start the download, not a map over
    /// missing art and not a level screen.
    func testLevelFiftyPreparesAnUnreadyNextWorld() throws {
        let harness = try makeHarness()
        for level in 1...ProgressRules.maxLevel {
            harness.progress.markLevelComplete(level: level, world: .p1, language: .en)
        }
        XCTAssertEqual(harness.model.availability(of: .p2), .needsDownload)

        let state = LevelCompleteState(world: .p1, level: 50)
        XCTAssertEqual(harness.model.nextAction(for: state), .prepareWorld(.p2))

        harness.model.openLevel(50)
        harness.model.levelComplete = state
        harness.model.advanceLevelComplete()

        XCTAssertNil(harness.model.levelComplete)
        XCTAssertEqual(harness.model.downloadCardWorld, .p2)
        XCTAssertEqual(
            harness.model.route,
            .level(world: .p1, level: 50),
            "The card is presented over the finished level."
        )
    }

    /// With world 2 ready, Next opens its level 1 directly.
    func testLevelFiftyOpensTheReadyNextWorldsFirstLevel() throws {
        let pack = PackLocation(world: .p2, language: .en, voice: "default")
        let harness = try makeHarness(Options(readyPack: pack))
        for level in 1...ProgressRules.maxLevel {
            harness.progress.markLevelComplete(level: level, world: .p1, language: .en)
        }
        XCTAssertEqual(harness.model.availability(of: .p2), .ready)

        let state = LevelCompleteState(world: .p1, level: 50)
        XCTAssertEqual(harness.model.nextAction(for: state), .nextWorld(.p2))

        harness.model.openLevel(50)
        harness.model.levelComplete = state
        harness.model.advanceLevelComplete()

        XCTAssertEqual(harness.model.activeWorld, .p2)
        XCTAssertEqual(harness.model.route, .level(world: .p2, level: 1))
        XCTAssertNotNil(harness.model.session)
    }

    /// World 3's level 50 is the end of the content: the primary action is the
    /// Word Book.
    func testWorldThreeLevelFiftyOpensTheWordBook() throws {
        let harness = try makeHarness()
        let state = LevelCompleteState(world: .p3, level: 50)

        XCTAssertEqual(harness.model.nextAction(for: state), .wordBook)

        harness.model.levelComplete = state
        harness.model.advanceLevelComplete()

        XCTAssertNil(harness.model.levelComplete)
        XCTAssertEqual(harness.model.route, .wordBook)
    }

    /// A bucket tap only prepares the word panel; the panel is Task 12's screen.
    /// The idle hint chain must stay paused until that panel mounts, otherwise a
    /// 10 s auto-place could complete a word and write progress behind a level
    /// with no panel on screen.
    func testOpeningABucketPausesTheHintChainUntilThePanelMounts() async throws {
        let harness = try makeHarness()
        harness.model.openLevelMap()
        harness.model.openLevel(1)

        let session = try XCTUnwrap(harness.model.session)
        session.hintInterval = 0.05

        harness.model.openBucket(0)

        XCTAssertNotNil(harness.model.wordPanel)
        XCTAssertEqual(session.buckets[0].status, .open)

        try await Task.sleep(nanoseconds: 400_000_000)

        let progress = harness.progress.worldProgress(world: .p1, language: .en)
        XCTAssertNil(
            progress.levelWords[1],
            "No word may complete while the panel is not mounted."
        )
        XCTAssertEqual(
            progress.metrics.correctPlacements,
            0,
            "A paused chain must not record an attempt."
        )
        XCTAssertEqual(session.hintStep, 0, "The paused chain must not advance.")
    }
}
