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
        var audio: AudioEngine?
        var client: PackClient = NoNetworkPackClient()
        var gameCenter: GameCenterProviding?
    }

    /// Records the audio policy's decisions without a player or a clip.
    private final class SpyAudioOutput: AudioOutput {
        var onVoiceEnded: (() -> Void)?
        var onSFXEnded: (() -> Void)?

        var playedSFX: [String] = []
        var playedVoices: [URL] = []
        var stopVoiceCount = 0

        func activate() {}
        func playMusic() {}
        func stopMusic() {}
        func duckMusic() {}
        func restoreMusic() {}
        func playVoice(url: URL) { playedVoices.append(url) }
        func stopVoice() { stopVoiceCount += 1 }
        func playSFX(_ name: String) { playedSFX.append(name) }
        func stopSFX() {}
        func setVolumes(_ volumes: Volumes) {}
        func setVoiceEnabled(_ enabled: Bool) {}
        func handleBackground() {}
        func handleForeground() {}
    }

    /// Records which packs the manager asks for. Every request fails offline,
    /// so a recorded request proves the download path ran without touching the
    /// network or needing a real host.
    private final class RecordingPackClient: PackClient, @unchecked Sendable {
        private let lock = NSLock()
        private var packs: [PackLocation] = []

        var requested: [PackLocation] {
            lock.lock()
            defer { lock.unlock() }
            return packs
        }

        func manifest(for pack: PackLocation) async throws -> PackManifest {
            lock.lock()
            packs.append(pack)
            lock.unlock()
            throw PackClientError.transport(code: .notConnectedToInternet)
        }

        func file(at path: String, in pack: PackLocation) async throws -> Data {
            throw PackClientError.transport(code: .notConnectedToInternet)
        }
    }

    private func makeHarness(_ options: Options = Options()) throws -> Harness {        let content = try ContentLoader.load(bundle: Bundle(for: ContentBundleAnchor.self))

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
            client: options.client,
            store: store
        )
        let audio = options.audio ?? AudioEngine(
            output: SilentAudioOutput(),
            voiceURL: { _, _, _ in nil }
        )
        let model = AppModel(
            content: content,
            progress: progress,
            audio: audio,
            downloads: downloads,
            gameCenter: options.gameCenter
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

    // MARK: - Narrator packs

    /// R30: Italian world 2–3 packs are per narrator. A narrator change must
    /// prepare the active world's new pack, not leave the world reporting
    /// `.missing` until the parent finds the download screen.
    func testChangingTheNarratorPreparesTheActiveWorldsNewPack() async throws {
        let narratorPack = PackLocation(world: .p2, language: .it, voice: "narratrice")
        let harness = try makeHarness(
            Options(language: .it, activeWorld: .p2, readyPack: narratorPack)
        )
        XCTAssertEqual(harness.model.availability(of: .p2), .ready)

        harness.model.setNarrator("chiara")

        XCTAssertEqual(harness.progress.settings.voice, "chiara")
        XCTAssertEqual(harness.model.packVoice, "chiara")

        // The test pack client is offline, so a failed state is the positive
        // evidence that `ensurePack` ran for chiara. Without the call the new
        // narrator's pack would stay `.missing`.
        for _ in 0..<200 {
            if case .failed = harness.model.packStatus(for: .p2) {
                return
            }
            try await Task.sleep(nanoseconds: 5_000_000)
        }
        XCTFail("Changing the narrator must prepare the active world's new pack.")
    }

    // MARK: - Grown-ups downloads

    /// The grown-ups download screen exists to pre-download worlds 2–3 before
    /// they unlock. Its per-world action must bypass the unlock gate (unlike
    /// `ensureWorldReady` and every level/map entry point) and still leave the
    /// world locked.
    func testDownloadWorldStartsALockedWorldsPackWithoutUnlockingIt() async throws {
        let client = RecordingPackClient()
        let harness = try makeHarness(Options(client: client))
        XCTAssertEqual(harness.model.availability(of: .p2), .locked)

        await harness.model.downloadWorld(.p2)

        XCTAssertEqual(
            client.requested,
            [PackLocation(world: .p2, language: .en, voice: "default")],
            "The row action must ask for the locked world's pack."
        )
        XCTAssertEqual(
            harness.model.availability(of: .p2),
            .locked,
            "Pre-downloading must not unlock the world."
        )

        harness.model.openWorld(.p2)
        XCTAssertEqual(harness.model.route, .home, "The world switch still keeps its unlock gate.")
        XCTAssertNil(harness.model.downloadCardWorld)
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

    // MARK: - Collection screens

    /// A Word Book chip has no live session, so `hearWord(level:wordIndex:)`
    /// resolves the saved word's clip from the level content. An out-of-range
    /// word index is silent instead of playing the wrong clip.
    func testTheWordBookPlaysTheSavedWordsClip() throws {
        let output = SpyAudioOutput()
        let voiceURL = URL(fileURLWithPath: "/tmp/letter-buckets-wordbook.mp3")
        let engine = AudioEngine(output: output) { _, _, _ in voiceURL }
        let harness = try makeHarness(Options(audio: engine))

        harness.model.hearWord(level: 1, wordIndex: 0)
        XCTAssertEqual(
            output.playedVoices,
            [voiceURL],
            "An unlocked chip must play the word's clip."
        )

        harness.model.hearWord(level: 1, wordIndex: 9)
        XCTAssertEqual(
            output.playedVoices,
            [voiceURL],
            "A word index outside the level must play nothing."
        )
    }

    // MARK: - Completion cue and focus

    /// The level flourish must not start under the word panel. Task 12 starts
    /// the solved word's clip 0.7 s after its chime, and a voice stops active
    /// SFX; playing `level-complete` inside the third-word completion would cut
    /// it. It now plays at the panel-close promotion, after the voice is
    /// stopped.
    func testTheLevelCuePlaysAfterThePanelAndTheWordVoice() throws {
        let output = SpyAudioOutput()
        let voiceURL = URL(fileURLWithPath: "/tmp/letter-buckets-test-voice.mp3")
        let engine = AudioEngine(output: output) { _, _, _ in voiceURL }
        let harness = try makeHarness(Options(audio: engine))
        let model = harness.model

        model.openLevelMap()
        model.openLevel(1)

        _ = try solveWord(model, index: 0)
        model.closeWordPanel()
        _ = try solveWord(model, index: 1)
        model.closeWordPanel()
        _ = try solveWord(model, index: 2)

        XCTAssertNil(
            model.levelComplete,
            "The card must stay deferred while the word panel is still open."
        )
        XCTAssertEqual(
            output.playedSFX,
            [],
            "No level cue may start while the panel's word voice is still running."
        )

        // The clip Task 12 starts after `word-complete` is still sounding when
        // the child leaves the done card.
        let level = try XCTUnwrap(model.levelContent(1))
        engine.playVoice(language: .en, voice: "default", word: level.words[2])
        XCTAssertFalse(output.playedVoices.isEmpty)

        model.closeWordPanel()

        XCTAssertNotNil(model.levelComplete)
        XCTAssertEqual(
            output.playedSFX,
            ["level-complete"],
            "Closing the panel plays the level cue exactly once, after the voice."
        )
        XCTAssertGreaterThan(
            output.stopVoiceCount,
            0,
            "The panel close must stop the word clip before the effect."
        )
    }

    /// The level screen's focus restore is gated on this condition, so a
    /// completion card never gets VoiceOver pulled back to a bucket behind it.
    func testACompletionSuppressesTheBucketFocusRestore() throws {
        let harness = try makeHarness()
        let model = harness.model
        model.openLevelMap()
        model.openLevel(1)

        _ = try solveWord(model, index: 0)
        XCTAssertFalse(
            model.isCompletionPresentedOrPending,
            "A first or second word does not suppress the bucket focus restore."
        )
        model.closeWordPanel()

        _ = try solveWord(model, index: 1)
        XCTAssertFalse(model.isCompletionPresentedOrPending)
        model.closeWordPanel()

        _ = try solveWord(model, index: 2)
        XCTAssertTrue(
            model.isCompletionPresentedOrPending,
            "A completion waiting for the panel close must suppress the focus restore."
        )
        XCTAssertNil(model.levelComplete)

        model.closeWordPanel()

        XCTAssertTrue(
            model.isCompletionPresentedOrPending,
            "The shown completion card must keep suppressing the focus restore."
        )
        XCTAssertNotNil(model.levelComplete)
    }

    // MARK: - Game Center wiring

    /// A provider that records every call, so the app model's seam can be
    /// asserted without GameKit or the network.
    @MainActor
    private final class RecordingGameCenter: GameCenterProviding {
        var isAuthenticated = true
        var authenticateCalls = 0
        var reports: [AchievementProgress] = []
        var presentCalls = 0
        var onReport: (() -> Void)?
        var becomesAuthenticatedOnPresent = false

        func authenticate() async -> Bool {
            authenticateCalls += 1
            return isAuthenticated
        }

        func report(progress: AchievementProgress) async {
            reports.append(progress)
            onReport?()
        }

        func present() async {
            presentCalls += 1
            if becomesAuthenticatedOnPresent {
                isAuthenticated = true
            }
        }
    }

    func testLaunchAuthenticatesSilentlyAndSyncsLocalProgress() async throws {
        let gameCenter = RecordingGameCenter()
        let harness = try makeHarness(Options(gameCenter: gameCenter))

        let authenticated = await harness.model.startGameCenter()

        XCTAssertTrue(authenticated)
        XCTAssertEqual(gameCenter.authenticateCalls, 1)
        XCTAssertEqual(gameCenter.reports.count, 1)
        XCTAssertEqual(gameCenter.reports.first?.bestLevelsCleared, 0)
        XCTAssertEqual(
            gameCenter.presentCalls,
            0,
            "Silent launch must never present the sign-in screen."
        )
    }

    func testACompletedWordReportsTheProgressSnapshot() async throws {
        let reported = expectation(description: "Game Center report")
        let gameCenter = RecordingGameCenter()
        gameCenter.onReport = { reported.fulfill() }
        let harness = try makeHarness(Options(gameCenter: gameCenter))

        harness.model.openLevelMap()
        harness.model.openLevel(1)
        _ = try solveWord(harness.model, index: 0)

        await fulfillment(of: [reported], timeout: 2)

        let snapshot = try XCTUnwrap(gameCenter.reports.last)
        XCTAssertEqual(
            snapshot.bestWordsCompleted,
            1,
            "The completed word must be in the reported snapshot."
        )
        XCTAssertEqual(snapshot.cleared(in: .p1, language: .en), 0)
    }

    func testTheSignedOutSettingsActionPresentsTheSignInPath() async throws {
        let gameCenter = RecordingGameCenter()
        gameCenter.isAuthenticated = false
        let harness = try makeHarness(Options(gameCenter: gameCenter))

        await harness.model.presentGameCenterAchievements()

        XCTAssertEqual(
            gameCenter.presentCalls,
            1,
            "The signed-out Connect action must present, not silently authenticate."
        )
        XCTAssertEqual(
            gameCenter.authenticateCalls,
            0,
            "The explicit action owns the sign-in UI; it must not be a silent no-op."
        )
        XCTAssertTrue(gameCenter.reports.isEmpty, "A signed-out sync reports nothing.")
    }

    func testAnExplicitSignInMirrorsTheSavedProgress() async throws {
        let gameCenter = RecordingGameCenter()
        gameCenter.isAuthenticated = false
        gameCenter.becomesAuthenticatedOnPresent = true
        let harness = try makeHarness(Options(gameCenter: gameCenter))

        await harness.model.presentGameCenterAchievements()

        XCTAssertEqual(gameCenter.presentCalls, 1)
        XCTAssertEqual(
            gameCenter.reports.count,
            1,
            "After an explicit sign-in the saved progress must be mirrored immediately."
        )
    }

    /// Opens a bucket and walks the manual hint chain to its auto-place. Level 1
    /// words hide one letter, so three accepted presses complete the word.
    @discardableResult
    private func solveWord(_ model: AppModel, index: Int) throws -> LevelSession {
        model.openBucket(index)
        let session = try XCTUnwrap(model.session)
        for _ in 0..<3 {
            XCTAssertNotNil(session.requestHint(), "The hint chain must advance.")
        }
        XCTAssertEqual(
            session.buckets[index].status,
            .done,
            "Level 1's one-gap word must complete on the auto-place step."
        )
        return session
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
