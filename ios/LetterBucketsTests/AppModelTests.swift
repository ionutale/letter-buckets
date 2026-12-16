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
        let defaults: UserDefaults
        let key: String
    }

    private struct Options {
        var language: AppLanguage = .en
        var prepareSave: ((inout SaveData) -> Void)?
        var voice: String?
        var activeWorld: WorldID = .p1
        var readyPack: PackLocation?
        var packFiles: [String: Data] = [:]
        var audio: AudioEngine?
        var audioFactory: ((DownloadManager) -> AudioEngine)?
        var haptics: HapticsProviding?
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
        var playMusicCount = 0
        var stopMusicCount = 0

        func activate() {}
        func playMusic() { playMusicCount += 1 }
        func stopMusic() { stopMusicCount += 1 }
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

    /// Records the haptic policy's decisions without UIKit.
    private final class SpyHaptics: HapticsProviding {
        private(set) var events: [HapticEvent] = []
        func play(_ event: HapticEvent) { events.append(event) }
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
            try writeReadyPack(
                pack,
                version: content.version,
                to: store,
                files: options.packFiles
            )
        }

        var save = SaveData.makeDefault(language: options.language)
        if let voice = options.voice {
            save.settings.voice = voice
        }
        if options.activeWorld != .p1 {
            var locale = save[options.language]
            var worldOne = locale[.p1]
            worldOne.clearedThrough = ProgressRules.maxLevel
            locale[.p1] = worldOne
            save[options.language] = locale
            save.settings.activeWorld = options.activeWorld
        }
        options.prepareSave?(&save)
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
        let audio: AudioEngine
        if let injected = options.audio {
            audio = injected
        } else if let factory = options.audioFactory {
            audio = factory(downloads)
        } else {
            audio = AudioEngine(
                output: SilentAudioOutput(),
                voiceURL: { _, _, _, _ in nil }
            )
        }
        let model = AppModel(
            content: content,
            progress: progress,
            audio: audio,
            downloads: downloads,
            gameCenter: options.gameCenter,
            haptics: options.haptics ?? Haptics()
        )

        addTeardownBlock {
            defaults.removePersistentDomain(forName: suite)
            try? FileManager.default.removeItem(at: packRoot)
        }
        return Harness(model: model, progress: progress, defaults: defaults, key: key)
    }

    /// Writes the smallest pack the readiness check accepts: the requested
    /// assets plus a same-scope manifest at the content version. Hashes are
    /// verified during download, not by readiness.
    private func writeReadyPack(
        _ pack: PackLocation,
        version: Int,
        to store: PackStore,
        files: [String: Data] = [:]
    ) throws {
        var assets = files
        if assets["plates/l01.webp"] == nil {
            assets["plates/l01.webp"] = Data(
                "\(pack.world.rawValue)-\(pack.language.rawValue)-plate".utf8
            )
        }
        let entries = assets.keys.sorted().map { path in
            PackFile(path: path, bytes: assets[path]!.count, sha256: "")
        }
        let manifest = PackManifest(
            version: version,
            world: pack.world.rawValue,
            language: pack.language.rawValue,
            voice: pack.voice,
            totalBytes: assets.values.reduce(0) { $0 + $1.count },
            files: entries
        )
        for (path, data) in assets {
            try store.write(data, to: path, in: pack)
        }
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

    // MARK: - World 2–3 voice and review preview

    /// The smallest world-2 pack that can play a word: the plate, the clue and
    /// the MP3 the level's first word names.
    private func p2Assets(content: ContentBundle) throws -> [String: Data] {
        let level = try XCTUnwrap(content.level(world: .p2, language: .en, level: 1))
        let word = try XCTUnwrap(level.words.first)
        let clip = try XCTUnwrap(word.audio["default"])
        return [
            level.plate: Data("p2-plate".utf8),
            word.clue: Data("p2-clue".utf8),
            clip: Data("p2-mp3".utf8),
        ]
    }

    /// The same smallest pack for an Italian narrator: the pack path is flat and
    /// carries only the narrator the pack was downloaded for.
    private func p2ItalianAssets(content: ContentBundle) throws -> [String: Data] {
        let level = try XCTUnwrap(content.level(world: .p2, language: .it, level: 1))
        let word = try XCTUnwrap(level.words.first)
        let clip = try XCTUnwrap(word.audio["narratrice"])
        return [
            level.plate: Data("p2-plate".utf8),
            word.clue: Data("p2-clue".utf8),
            clip: Data("p2-mp3".utf8),
        ]
    }

    /// The p2/p3 clips are flat pack paths, not bundle paths. The shipping
    /// resolver must read the downloaded pack for a world 2 word; otherwise a
    /// bucket-open is silent even though the pack is ready.
    func testWorldTwoVoiceResolvesFromTheDownloadedPackEndToEnd() throws {
        let content = try ContentLoader.load(bundle: Bundle(for: ContentBundleAnchor.self))
        let pack = PackLocation(world: .p2, language: .en, voice: "default")
        let assets = try p2Assets(content: content)
        let output = SpyAudioOutput()

        let harness = try makeHarness(
            Options(
                activeWorld: .p2,
                readyPack: pack,
                packFiles: assets,
                audioFactory: { downloads in
                    AudioEngine(output: output) { language, voice, word, world in
                        AppModel.wordClipURL(
                            for: word,
                            world: world,
                            language: language,
                            voice: voice,
                            downloads: downloads,
                            bundle: Bundle(for: ContentBundleAnchor.self)
                        )
                    }
                }
            )
        )

        let level = try XCTUnwrap(content.level(world: .p2, language: .en, level: 1))
        let word = try XCTUnwrap(level.words.first)
        let path = try XCTUnwrap(word.audio["default"])
        let expected = try XCTUnwrap(harness.model.assetURL(for: path, world: .p2))
        XCTAssertTrue(
            expected.path.contains("/v1/p2/en/default/"),
            "World 2 must resolve inside the downloaded pack: \(expected.path)"
        )
        XCTAssertTrue(
            FileManager.default.fileExists(atPath: expected.path),
            "The resolved world 2 clip must be a real pack file."
        )

        harness.model.openLevelMap()
        harness.model.openLevel(1)
        harness.model.openBucket(0)
        XCTAssertEqual(
            output.playedVoices.last,
            expected,
            "Opening a world 2 bucket must play the pack clip, not a bundle miss."
        )

        output.playedVoices.removeAll()
        harness.model.hearWord()
        XCTAssertEqual(
            output.playedVoices,
            [expected],
            "The panel's hear-word button must resolve the same pack clip."
        )
    }

    /// App Review needs worlds 2–3 without clearing fifty levels. The
    /// grown-ups preview opens a ready world and its map without writing
    /// progress, and the child unlock gate still reports the world locked.
    func testPreviewWorldOpensAReadyLockedWorldWithoutUnlockingIt() throws {
        let content = try ContentLoader.load(bundle: Bundle(for: ContentBundleAnchor.self))
        let pack = PackLocation(world: .p2, language: .en, voice: "default")
        let harness = try makeHarness(
            Options(readyPack: pack, packFiles: try p2Assets(content: content))
        )

        XCTAssertFalse(harness.progress.isWorldUnlocked(.p2, language: .en))

        harness.model.previewWorld(.p2)

        XCTAssertEqual(harness.model.activeWorld, .p2)
        XCTAssertEqual(harness.model.route, .levelMap)
        XCTAssertFalse(
            harness.progress.isWorldUnlocked(.p2, language: .en),
            "Preview must not unlock the world for the child."
        )
        XCTAssertEqual(
            harness.progress.worldProgress(world: .p2, language: .en).clearedThrough,
            0,
            "Preview must not write clearedThrough."
        )
        XCTAssertEqual(
            harness.model.currentLevel,
            1,
            "Preview opens the world at its first playable level."
        )

        harness.model.openLevel(1)
        XCTAssertEqual(harness.model.route, .level(world: .p2, level: 1))
        XCTAssertNotNil(harness.model.session)

        // Back from the level stays in the preview map; the next back leaves
        // the preview and the child again starts from world 1.
        harness.model.goBack()
        XCTAssertEqual(harness.model.route, .levelMap)
        harness.model.goBack()
        XCTAssertEqual(harness.model.route, .home)
        XCTAssertEqual(harness.model.activeWorld, .p1)
        XCTAssertFalse(harness.progress.isWorldUnlocked(.p2, language: .en))
    }

    /// Previewing a world whose pack is not ready must not fake a map over
    /// missing art; it opens the preparation card, exactly like Play.
    func testPreviewWorldWithoutItsPackOpensThePreparationCard() throws {
        let harness = try makeHarness()

        harness.model.previewWorld(.p2)

        XCTAssertEqual(harness.model.route, .home)
        XCTAssertEqual(harness.model.downloadCardWorld, .p2)
        XCTAssertEqual(harness.model.activeWorld, .p1)
    }

    /// Entering a preview must start the loop; leaving it must stop the loop,
    /// while the preview level's back and the normal Play route stay untouched.
    func testPreviewStartsMusicAndLeavingPreviewStopsIt() throws {
        let content = try ContentLoader.load(bundle: Bundle(for: ContentBundleAnchor.self))
        let pack = PackLocation(world: .p2, language: .en, voice: "default")
        let output = SpyAudioOutput()
        let engine = AudioEngine(output: output) { _, _, _, _ in nil }
        let harness = try makeHarness(
            Options(
                readyPack: pack,
                packFiles: try p2Assets(content: content),
                audio: engine
            )
        )

        harness.model.previewWorld(.p2)

        XCTAssertEqual(harness.model.route, .levelMap)
        XCTAssertEqual(output.playMusicCount, 1, "Preview must start the music loop.")
        XCTAssertTrue(engine.isMusicPlaying)

        // A preview level and its back to the map stay inside the preview.
        harness.model.openLevel(1)
        harness.model.goBack()
        XCTAssertEqual(harness.model.route, .levelMap)
        XCTAssertEqual(
            output.stopMusicCount,
            0,
            "Staying inside the preview must not stop its music."
        )

        // The map's back leaves the preview: the loop stops with it.
        harness.model.goBack()
        XCTAssertEqual(harness.model.route, .home)
        XCTAssertEqual(output.stopMusicCount, 1, "Leaving preview must stop the music loop.")
        XCTAssertFalse(engine.isMusicPlaying)
        XCTAssertFalse(harness.model.audio.isMusicPlaying)

        // The ordinary route still starts its own loop, unaffected by the
        // preview's stop.
        harness.model.play()
        XCTAssertEqual(output.playMusicCount, 2, "Normal Play must still start the music.")
        XCTAssertEqual(
            output.stopMusicCount,
            1,
            "A normal map entry must not stop music left over from Play."
        )
    }

    /// A world 2–3 pack carries only its downloaded narrator. Auditioning a
    /// different narrator must fall back to the bundled world-1 clip instead of
    /// resolving into a pack path that is not on disk.
    func testAuditioningANarratorOnADownloadedWorldFallsBackToTheBundledClip() throws {
        let content = try ContentLoader.load(bundle: Bundle(for: ContentBundleAnchor.self))
        let pack = PackLocation(world: .p2, language: .it, voice: "narratrice")
        let output = SpyAudioOutput()
        let harness = try makeHarness(
            Options(
                language: .it,
                activeWorld: .p2,
                readyPack: pack,
                packFiles: try p2ItalianAssets(content: content),
                audioFactory: { downloads in
                    AudioEngine(output: output) { language, voice, word, world in
                        AppModel.wordClipURL(
                            for: word,
                            world: world,
                            language: language,
                            voice: voice,
                            downloads: downloads,
                            bundle: Bundle(for: ContentBundleAnchor.self)
                        )
                    }
                }
            )
        )

        let model = harness.model
        let p2Word = try XCTUnwrap(
            content.level(world: .p2, language: .it, level: 1)?.words.first
        )
        let packPath = try XCTUnwrap(p2Word.audio["narratrice"])
        let packURL = try XCTUnwrap(model.assetURL(for: packPath, world: .p2))
        XCTAssertTrue(packURL.path.contains("/v1/p2/it/narratrice/"))

        model.previewNarrator("narratrice")
        XCTAssertEqual(
            output.playedVoices.last,
            packURL,
            "The downloaded narrator must audition from its own pack clip."
        )

        let p1Word = try XCTUnwrap(
            content.level(world: .p1, language: .it, level: 1)?.words.first
        )
        let p1Path = try XCTUnwrap(p1Word.audio["chiara"])
        let bundledURL = try XCTUnwrap(
            ContentLoader.assetURL(
                for: p1Path,
                in: Bundle(for: ContentBundleAnchor.self)
            )
        )

        model.previewNarrator("chiara")
        XCTAssertEqual(
            output.playedVoices.last,
            bundledURL,
            "An absent narrator pack must fall back to the bundled world-1 clip, never silence."
        )
        XCTAssertEqual(model.activeWorld, .p2, "Auditioning must not change the active world.")
    }

    // MARK: - Haptics

    /// A correct placement is a light tap, a wrong one is soft, and a level
    /// completion adds the success notification exactly once.
    func testPlacementsWrongLettersAndLevelCompletionFireHaptics() throws {
        let haptics = SpyHaptics()
        let harness = try makeHarness(Options(haptics: haptics))
        let model = harness.model

        model.openLevelMap()
        model.openLevel(1)
        model.openBucket(0)

        let session = try XCTUnwrap(model.session)
        let gap = try XCTUnwrap(session.word?.spec.gaps.first)
        _ = session.place(tileID: "not-a-real-tile", slot: gap)
        XCTAssertEqual(
            haptics.events.last,
            .wrongPlacement,
            "A rejected tile must use the soft wrong-letter haptic."
        )

        _ = try solveWord(model, index: 0)
        XCTAssertTrue(
            haptics.events.contains(.tilePlaced),
            "A correct placement must use the light haptic."
        )
        model.closeWordPanel()

        _ = try solveWord(model, index: 1)
        model.closeWordPanel()
        _ = try solveWord(model, index: 2)

        XCTAssertEqual(
            haptics.events.filter { $0 == .levelComplete }.count,
            1,
            "A completed level fires the success notification exactly once."
        )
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

    /// The spec starts the next world's pack when level 50 is cleared, not
    /// only when the completion card's Next is tapped. The completion callback
    /// is the clear moment, so it must ask the download manager immediately.
    func testClearingLevelFiftyStartsTheNextWorldsPack() async throws {
        let client = RecordingPackClient()
        let harness = try makeHarness(Options(client: client))

        for level in 1..<ProgressRules.maxLevel {
            harness.progress.markLevelComplete(level: level, world: .p1, language: .en)
        }
        harness.model.openLevelMap()
        harness.model.openLevel(50)
        let session = try XCTUnwrap(harness.model.session)
        XCTAssertEqual(
            harness.model.availability(of: .p2),
            .locked,
            "World 2 must stay locked until play clears world 1's level 50."
        )

        // The session owns the third-word completion callback; invoking it is
        // the same path a real completion takes, without playing fifty levels.
        session.onLevelComplete?(ProgressRules.maxLevel)

        XCTAssertEqual(
            harness.model.availability(of: .p2),
            .needsDownload,
            "Recording the clear unlocks world 2 without the card or a pack."
        )
        XCTAssertNil(
            harness.model.downloadCardWorld,
            "Readiness starts on the clear, not from the completion card's Next action."
        )
        XCTAssertEqual(harness.model.route, .level(world: .p1, level: 50))

        let expected = PackLocation(world: .p2, language: .en, voice: "default")
        for _ in 0..<200 {
            if client.requested.contains(expected) { return }
            try await Task.sleep(nanoseconds: 5_000_000)
        }
        XCTFail("Clearing level 50 must start world 2's pack download.")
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
        let engine = AudioEngine(output: output) { _, _, _, _ in voiceURL }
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
        let engine = AudioEngine(output: output) { _, _, _, _ in voiceURL }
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
        engine.playVoice(language: .en, voice: "default", word: level.words[2], world: .p1)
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

    // MARK: - Manual hint availability

    /// A completed word is review-only. Easy mode's unlimited budget must not
    /// leave the lightbulb enabled on a word no hint can advance.
    func testTheHintIsUnavailableOnACompleteWord() throws {
        let harness = try makeHarness()

        XCTAssertEqual(harness.model.mode, .easy)
        XCTAssertTrue(
            harness.model.canRequestHint(level: 1, isWordComplete: false),
            "Easy mode's unlimited budget offers the hint on an open word."
        )
        XCTAssertFalse(
            harness.model.canRequestHint(level: 1, isWordComplete: true),
            "A complete word must not offer a hint."
        )
    }

    /// The budget rule stays: Hard mode's chapter reserve turns the same answer
    /// off once every press has been spent.
    func testTheHintIsUnavailableWhenTheChapterBudgetIsSpent() throws {
        let harness = try makeHarness()
        harness.progress.setMode(.hard)
        for _ in 0..<5 {
            XCTAssertTrue(
                harness.progress.spendHint(
                    mode: .hard,
                    level: 1,
                    world: .p1,
                    language: .en
                )
            )
        }

        XCTAssertEqual(harness.model.hintsRemaining(level: 1), 0)
        XCTAssertFalse(harness.model.canRequestHint(level: 1, isWordComplete: false))
    }

    // MARK: - Narrator catalogue

    /// R62: a save that names a narrator the content no longer exports is
    /// repaired from the bundled catalogue, not from a second hard-coded list.
    func testAStaleSavedNarratorIsRepairedFromTheContentCatalogue() throws {
        let harness = try makeHarness(Options(voice: "removed-narrator"))
        let defaultVoice = try XCTUnwrap(
            harness.model.narratorVoices.first(where: \.isDefault)
        ).id

        XCTAssertEqual(harness.progress.settings.voice, defaultVoice)
        XCTAssertFalse(
            harness.model.narratorVoices.contains { $0.id == "removed-narrator" }
        )
    }

    func testAKnownSavedNarratorIsKept() throws {
        let harness = try makeHarness(Options(voice: "chiara"))
        XCTAssertEqual(harness.progress.settings.voice, "chiara")
    }

    // MARK: - Release language scope

    func testReleaseScopeExposesOnlyEnglishAndItalian() {
        XCTAssertEqual(AppLanguage.releaseCases, [.en, .it])
        XCTAssertEqual(Set(AppLanguage.parkedCases), [.ro, .de, .ru])
        XCTAssertEqual(
            Set(AppLanguage.releaseCases + AppLanguage.parkedCases),
            Set(AppLanguage.allCases)
        )
        XCTAssertEqual(AppLanguage.allCases.count, 5, "The catalog and save keep all five languages.")
    }

    func testParkedDeviceLanguagesStartInEnglish() {
        XCTAssertEqual(AppLanguage.systemDefault(preferredLanguages: ["it-IT"]), .it)
        XCTAssertEqual(AppLanguage.systemDefault(preferredLanguages: ["ro-MD"]), .en)
        XCTAssertEqual(AppLanguage.systemDefault(preferredLanguages: ["de-AT"]), .en)
        XCTAssertEqual(AppLanguage.systemDefault(preferredLanguages: ["ru-RU"]), .en)
        XCTAssertEqual(
            AppLanguage.systemDefault(preferredLanguages: ["ro-MD", "it-IT"]),
            .it,
            "The first released language in the system preference list wins."
        )
        XCTAssertEqual(AppLanguage.systemDefault(preferredLanguages: ["fr-FR", "en-GB"]), .en)
        XCTAssertEqual(AppLanguage.systemDefault(preferredLanguages: []), .en)
    }

    /// A save from a dev build parked on Romanian opens in English, persists
    /// the normalized language and keeps Romanian and Italian progress intact.
    func testASavedParkedLanguageNormalizesToEnglishAndKeepsItsProgress() throws {
        let harness = try makeHarness(Options(prepareSave: { save in
            save.settings.language = .ro
            var romanian = save[.ro]
            var romanianWorld = romanian[.p1]
            romanianWorld.clearedThrough = 7
            romanianWorld.levelWords[1] = [0, 1, 2]
            romanian[.p1] = romanianWorld
            save[.ro] = romanian

            var italian = save[.it]
            var italianWorld = italian[.p1]
            italianWorld.clearedThrough = 2
            italian[.p1] = italianWorld
            save[.it] = italian
        }))

        XCTAssertEqual(harness.model.language, .en)
        XCTAssertEqual(harness.progress.settings.language, .en)
        XCTAssertEqual(harness.model.currentLevel, 1)
        XCTAssertEqual(
            harness.progress.progress(language: .ro)[.p1].clearedThrough,
            7,
            "Normalizing must not delete the parked language's progress."
        )
        XCTAssertEqual(harness.progress.progress(language: .ro)[.p1].levelWords[1], [0, 1, 2])
        XCTAssertEqual(harness.progress.progress(language: .it)[.p1].clearedThrough, 2)

        let reloaded = ProgressStore(defaults: harness.defaults, key: harness.key)
        XCTAssertEqual(reloaded.settings.language, .en)
        XCTAssertEqual(
            reloaded.progress(language: .ro)[.p1].clearedThrough,
            7,
            "Reloading the normalized save must keep the parked progress."
        )
    }

    // MARK: - Launch flags

    /// R86: hiding the system chrome is capture-only. A normal launch that
    /// happens to carry the flag must keep the real status bar and home
    /// indicator.
    func testHidingSystemUIOnlyAppliesToAUITestLaunch() {
        XCTAssertTrue(
            LaunchArguments(["--ui-test", "--ui-test-hide-system-ui"]).hidesSystemUI
        )
        XCTAssertFalse(LaunchArguments(["--ui-test"]).hidesSystemUI)
        XCTAssertFalse(LaunchArguments(["--ui-test-hide-system-ui"]).hidesSystemUI)
    }
}
