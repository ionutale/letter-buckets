import Combine
import Foundation

/// The one owner of app state: content, saved progress, audio, downloads and
/// the current route.
///
/// Views never build dependencies themselves. The live factory wires the
/// bundled world-1 assets and the real pack client; the UI-test factory wires a
/// deterministic save and a pack client that never reaches the network. Both
/// paths share the same injectable initialiser, so a future unit test can pass
/// a mock download manager without touching the app.
@MainActor
final class AppModel: ObservableObject {
    // MARK: - Dependencies

    let content: ContentBundle
    let progress: ProgressStore
    let audio: AudioEngine
    let downloads: DownloadManager
    let gameCenter: GameCenterProviding?

    // MARK: - Navigation and play state

    @Published private(set) var route: AppRoute = .home
    @Published private(set) var activeWorld: WorldID

    /// The level currently on the play screen. Task 11 mounts the level screen;
    /// the session is already wired to the progress callbacks below.
    @Published private(set) var session: LevelSession?

    /// Task 12 opens the word panel by setting this. `nil` means closed.
    @Published var wordPanel: WordPanelState?

    /// Task 13 shows the level-complete overlay by setting this.
    @Published var levelComplete: LevelCompleteState?

    /// The world whose preparation/download card is on screen.
    @Published private(set) var downloadCardWorld: WorldID?

    private var cancellables: Set<AnyCancellable> = []
    /// The idle hint cadence for sessions this model creates. Production waits
    /// 10 s; `--ui-test` shortens it so no test waits a real 10 s.
    private let hintInterval: TimeInterval

    // MARK: - Init

    init(
        content: ContentBundle,
        progress: ProgressStore,
        audio: AudioEngine,
        downloads: DownloadManager,
        gameCenter: GameCenterProviding? = nil,
        hintInterval: TimeInterval = 10
    ) {
        self.content = content
        self.progress = progress
        self.audio = audio
        self.downloads = downloads
        self.gameCenter = gameCenter
        self.hintInterval = hintInterval

        // A save can name a world that is locked in the current language or
        // whose pack was deleted outside the app. Never open the home on a
        // world whose art is missing.
        let storedWorld = progress.settings.activeWorld
        let storedLanguage = progress.settings.language
        let storedVoice = Self.packVoice(
            language: storedLanguage,
            voice: progress.settings.voice
        )
        let storedWorldIsUsable = storedWorld == .p1
            || (progress.isWorldUnlocked(storedWorld, language: storedLanguage)
                && downloads.isReady(
                    world: storedWorld,
                    language: storedLanguage,
                    voice: storedVoice
                ))
        self.activeWorld = storedWorldIsUsable ? storedWorld : .p1

        audio.setMuted(progress.settings.muted)
        audio.setVolumes(progress.settings.volumes)

        // SwiftUI does not observe nested observable objects. Forward their
        // changes so the home re-renders after a word, a setting or a pack
        // status changes.
        progress.objectWillChange
            .sink { [weak self] _ in self?.objectWillChange.send() }
            .store(in: &cancellables)
        downloads.objectWillChange
            .sink { [weak self] _ in self?.objectWillChange.send() }
            .store(in: &cancellables)
    }

    // MARK: - Current level and counts

    var language: AppLanguage { progress.settings.language }
    var mode: GameMode { progress.settings.mode }

    /// `min(50, clearedThrough + 1)` for the active world and language.
    var currentLevel: Int {
        progress.currentLevel(world: activeWorld, language: language)
    }

    var currentChapter: Int {
        ProgressRules.chapter(for: currentLevel)
    }

    var currentLevelContent: LevelContent? {
        content.level(world: activeWorld, language: language, level: currentLevel)
    }

    var currentTheme: String { currentLevelContent?.theme ?? "" }

    var chapterStamps: [Int] {
        progress.worldProgress(world: activeWorld, language: language).chapterStamps
    }

    // MARK: - Level map

    /// The highest level finished in the active world and language. Every level
    /// at or below it is done; the level after it is the current one.
    var clearedThrough: Int {
        progress.worldProgress(world: activeWorld, language: language).clearedThrough
    }

    func isLevelDone(_ level: Int) -> Bool {
        (1...ProgressRules.maxLevel).contains(level) && level <= clearedThrough
    }

    func isLevelOpen(_ level: Int) -> Bool {
        progress.isLevelOpen(level, world: activeWorld, language: language)
    }

    /// The localized chapter name from the content, with a plain fallback so a
    /// damaged bundle never shows an empty tab.
    func chapterName(_ chapter: Int) -> String {
        content.chapterName(world: activeWorld, language: language, chapter: chapter)
            ?? String(localized: "Chapter \(chapter)")
    }

    func levelContent(_ level: Int) -> LevelContent? {
        content.level(world: activeWorld, language: language, level: level)
    }

    func levelTheme(_ level: Int) -> String {
        levelContent(level)?.theme ?? ""
    }

    var wordsUnlocked: Int {
        progress.worldProgress(world: activeWorld, language: language).unlocked.count
    }

    var wordsTotal: Int { ProgressRules.maxLevel * ProgressRules.wordsPerLevel }

    var stickersUnlocked: Int {
        progress.stickerLevels(world: activeWorld, language: language).count
    }

    var stickersTotal: Int { ProgressRules.maxLevel }

    /// Whole-number accuracy for the active world, or 0 before the first try.
    var accuracy: Int {
        let metrics = progress.worldProgress(world: activeWorld, language: language).metrics
        let attempts = metrics.correctPlacements + metrics.wrongPlacements
        guard attempts > 0 else { return 0 }
        return Int((Double(metrics.correctPlacements) / Double(attempts) * 100).rounded())
    }

    // MARK: - Asset resolution

    /// Resolves an export-relative path for the active (or explicit) world.
    /// World 1 lives in the bundle; worlds 2–3 resolve only through a ready
    /// downloaded pack.
    func assetURL(for relativePath: String, world: WorldID? = nil) -> URL? {
        let target = world ?? activeWorld
        if target == .p1 {
            return ContentLoader.assetURL(for: relativePath, in: .main)
        }
        return downloads.localURL(
            for: relativePath,
            world: target,
            language: language,
            voice: packVoice
        )
    }

    /// The three fanned clue images for the current level. Missing art becomes
    /// an empty paper card; the cover never crashes or shows a blank board.
    var coverClueURLs: [URL?] {
        guard let level = currentLevelContent else {
            return Array(repeating: nil, count: ProgressRules.wordsPerLevel)
        }
        return level.words.prefix(ProgressRules.wordsPerLevel).map { word in
            assetURL(for: word.clue)
        }
    }

    /// Packs for the four non-Italian languages use the export's `default`
    /// audio key; Italian packs are per narrator. Never pass the stored
    /// narrator id to a pack that does not have it.
    var packVoice: String {
        Self.packVoice(language: language, voice: progress.settings.voice)
    }

    static func packVoice(language: AppLanguage, voice: String) -> String {
        language == .it ? voice : "default"
    }

    // MARK: - World readiness

    func availability(of world: WorldID) -> WorldAvailability {
        guard progress.isWorldUnlocked(world, language: language) else {
            return .locked
        }
        guard world != .p1 else {
            return .ready
        }
        switch downloads.status(world: world, language: language, voice: packVoice) {
        case .ready:
            return .ready
        case let .downloading(progress):
            return .downloading(progress: progress)
        case let .failed(message):
            return .failed(message: message)
        case .missing:
            return .needsDownload
        }
    }

    // MARK: - Navigation

    /// Play starts the music (mute is already applied) and opens the level map.
    /// The map itself re-checks readiness, so a world whose pack disappeared
    /// after launch opens the preparation card instead.
    func play() {
        audio.startMusic()
        openLevelMap()
    }

    /// Selects a world only when it is unlocked **and** playable. A world that
    /// is unlocked but not downloaded opens the preparation card instead; it
    /// never opens its level map with missing art.
    func openWorld(_ world: WorldID) {
        guard progress.isWorldUnlocked(world, language: language) else { return }
        guard world == .p1 || downloads.isReady(
            world: world,
            language: language,
            voice: packVoice
        ) else {
            downloadCardWorld = world
            return
        }
        activate(world)
    }

    func openLevel(_ level: Int) {
        // The map is guarded, but a pack can disappear between the map and the
        // tap. Never open a level with missing art.
        guard activeWorld == .p1 || availability(of: activeWorld) == .ready else {
            downloadCardWorld = activeWorld
            return
        }
        guard content.level(world: activeWorld, language: language, level: level) != nil else {
            return
        }
        leaveLevelIfActive()
        audio.stopVoice()
        wordPanel = nil
        levelComplete = nil
        session = makeSession(level: level, world: activeWorld)
        route = .level(world: activeWorld, level: level)
    }

    /// Opens the map only when the active world is playable. If its pack became
    /// unready after launch (a narrator or language change, or a deleted pack),
    /// the preparation card is the destination — never a map over missing art.
    /// Play, the Levels shelf, the level's back action and any later caller share
    /// this gate.
    func openLevelMap() {
        leaveLevelIfActive()
        guard activeWorld == .p1 || availability(of: activeWorld) == .ready else {
            downloadCardWorld = activeWorld
            return
        }
        route = .levelMap
    }

    func openWordBook() {
        leaveLevelIfActive()
        route = .wordBook
    }

    func openAlbum() {
        leaveLevelIfActive()
        route = .album
    }

    func openProgress() {
        leaveLevelIfActive()
        route = .progress
    }

    func openSettings() {
        leaveLevelIfActive()
        downloadCardWorld = nil
        route = .settings
    }

    /// Back behaviour that keeps the word panel and music consistent.
    ///
    /// Back from a level is a map entry point like Play and the Levels shelf, so
    /// it re-checks the readiness gate instead of assigning `.levelMap` (R33).
    /// A world whose pack became unready during the level lands on the home with
    /// its preparation card, never on a map over missing art.
    func goBack() {
        switch route {
        case .home:
            break
        case .level:
            leaveLevelIfActive()
            route = .home
            openLevelMap()
        case .levelMap, .wordBook, .album, .progress, .settings:
            route = .home
        }
    }

    private func activate(_ world: WorldID) {
        leaveLevelIfActive()
        downloadCardWorld = nil
        activeWorld = world
        progress.setActiveWorld(world)
        route = .levelMap
    }

    /// R32: `session != nil` exactly while the `.level` route is active. Every
    /// route change away from a live level stops the voice and drops the
    /// session, the panel and the completion carrier.
    private func leaveLevelIfActive() {
        guard case .level = route else { return }
        audio.stopVoice()
        session = nil
        wordPanel = nil
        levelComplete = nil
    }

    // MARK: - Level screen

    var isMuted: Bool { progress.settings.muted }

    /// Sound applies to the engine first, then persists. Task 15's settings
    /// screen uses the same pair.
    func setMuted(_ muted: Bool) {
        audio.setMuted(muted)
        progress.setMuted(muted)
    }

    /// Opens one bucket and asks the word panel to show it. Task 12 mounts the
    /// panel; the session and the voice are already here.
    ///
    /// The idle hint chain is paused straight away: it would otherwise arm a
    /// 10 s auto-place behind a level with no panel on screen. Task 12 calls
    /// `session.resumeHints()` when the panel appears.
    func openBucket(_ index: Int) {
        guard let session, session.content.words.indices.contains(index) else { return }
        session.openBucket(index)
        session.pauseHints()
        wordPanel = WordPanelState(level: session.level, wordIndex: index)
        audio.playVoice(
            language: language,
            voice: progress.settings.voice,
            word: session.content.words[index]
        )
    }

    /// Clears this level's three words and attempt evidence, then reopens the
    /// level from the store. Unlocked words, `clearedThrough`, stamps, stickers
    /// and badges stay put.
    func playAgain() {
        guard let current = session else { return }
        audio.stopVoice()
        wordPanel = nil
        levelComplete = nil
        progress.playAgain(level: current.level, world: activeWorld, language: language)
        session = makeSession(level: current.level, world: activeWorld)
    }

    // MARK: - Word panel

    /// The panel's close action. The cover dismisses by clearing the carrier,
    /// so close is always `closeWord()` + `wordPanel = nil` — never `goBack()`,
    /// which would leave the level and drop the session.
    func closeWordPanel() {
        session?.closeWord()
        audio.stopVoice()
        wordPanel = nil
    }

    /// The panel's speaker button. The clip path lives in `WordContent.audio`,
    /// resolved by the engine; the view never builds a bundle or pack path.
    func hearWord() {
        guard
            let session,
            let index = session.openIndex,
            session.content.words.indices.contains(index)
        else { return }
        audio.playVoice(
            language: language,
            voice: progress.settings.voice,
            word: session.content.words[index]
        )
    }

    /// A completed word: the warm chime first, then the word itself. The engine
    /// never overlaps an effect with a voice, so the clip follows the chime
    /// instead of cancelling it.
    func playWordCompletion() {
        audio.playSFX("word-complete")
        Task { @MainActor [weak self] in
            try? await Task.sleep(nanoseconds: 700_000_000)
            guard let self, self.wordPanel != nil else { return }
            self.hearWord()
        }
    }

    /// Remaining manual hints for the panel's level, in the active world and
    /// language. Easy mode reports an unlimited reserve.
    func hintsRemaining(level: Int) -> Int {
        progress.hintsRemaining(
            mode: mode,
            level: level,
            world: activeWorld,
            language: language
        )
    }

    var isHintBudgetUnlimited: Bool { mode.hintsPerChapter == nil }

    var coachDone: Bool { progress.settings.coachDone }

    /// Dismisses coach step 1 or 2. “How to play” in Settings resets the flag.
    func dismissCoach() {
        progress.setCoachDone(true)
    }

    // MARK: - Downloads

    /// Starts or retries one world's pack. The card stays on screen while the
    /// status moves through downloading, failed and ready.
    func ensureWorldReady(_ world: WorldID) async {
        guard world != .p1,
              progress.isWorldUnlocked(world, language: language)
        else { return }
        await downloads.ensurePack(world: world, language: language, voice: packVoice)
    }

    func closeDownloadCard() {
        downloadCardWorld = nil
    }

    // MARK: - Settings

    func setLanguage(_ language: AppLanguage) {
        progress.setLanguage(language)
        downloadCardWorld = nil

        // Keep the selected world only when the new language can actually show
        // it; otherwise return to the always-ready world 1.
        let voice = Self.packVoice(language: language, voice: progress.settings.voice)
        let stillPlayable = activeWorld == .p1
            || (progress.isWorldUnlocked(activeWorld, language: language)
                && downloads.isReady(world: activeWorld, language: language, voice: voice))
        if !stillPlayable {
            activeWorld = .p1
            progress.setActiveWorld(.p1)
        }
    }

    func setNarrator(_ voice: String) {
        progress.setVoice(voice)
    }

    func setMode(_ mode: GameMode) {
        progress.setMode(mode)
    }

    func resetProgress() {
        audio.stopVoice()
        progress.reset()
        activeWorld = .p1
        session = nil
        wordPanel = nil
        levelComplete = nil
        downloadCardWorld = nil
        route = .home
    }

    // MARK: - Session wiring

    /// Creates a session with every progress callback attached. Task 12 adds
    /// hint locks and voice; the evidence contract is Task 7's.
    private func makeSession(level: Int, world: WorldID) -> LevelSession? {
        let language = self.language
        guard let levelContent = content.level(
            world: world,
            language: language,
            level: level
        ) else { return nil }

        let session = LevelSession(
            level: level,
            language: language,
            content: levelContent,
            progress: progress.worldProgress(world: world, language: language)
        )

        session.onAttempt = { [weak self] level, wordIndex, correct in
            self?.progress.recordAttempt(
                level: level,
                wordIndex: wordIndex,
                correct: correct,
                world: world,
                language: language
            )
        }
        session.onWordComplete = { [weak self] level, wordIndex, firstTry in
            self?.progress.markWordComplete(
                level: level,
                wordIndex: wordIndex,
                firstTry: firstTry,
                world: world,
                language: language
            )
        }
        session.onLevelComplete = { [weak self] level in
            self?.progress.markLevelComplete(
                level: level,
                world: world,
                language: language
            )
        }
        session.canRequestHint = { [weak self] in
            guard let self else { return false }
            return self.progress.hintsRemaining(
                mode: self.progress.settings.mode,
                level: level,
                world: world,
                language: language
            ) > 0
        }
        session.onHintUsed = { [weak self] level in
            guard let self else { return }
            self.progress.spendHint(
                mode: self.progress.settings.mode,
                level: level,
                world: world,
                language: language
            )
        }
        session.hintInterval = hintInterval
        return session
    }
}

// MARK: - Launch wiring

extension AppModel {
    /// The shipping app: bundled world-1 clips, the live pack host and the
    /// standard save.
    static func live(content: ContentBundle) -> AppModel {
        let clipURL: AVAudioOutput.ClipURLResolver = { path in
            ContentLoader.assetURL(for: path, in: .main)
        }
        let audio = AudioEngine(
            output: AVAudioOutput(clipURL: clipURL),
            voiceURL: { _, voice, word in
                let path = word.audio[voice] ?? word.audio["default"]
                return path.flatMap(clipURL)
            }
        )
        let config = PackConfig(
            baseURL: PackConfig.liveBaseURL,
            expectedVersion: content.version
        )
        let downloads = DownloadManager(
            config: config,
            client: URLSessionPackClient(baseURL: config.baseURL)
        )
        return AppModel(
            content: content,
            progress: ProgressStore(),
            audio: audio,
            downloads: downloads,
            gameCenter: UnavailableGameCenter()
        )
    }

    /// UI tests: a fresh English save, an isolated pack root and a client that
    /// always reports offline. The home therefore never waits for the network
    /// and every assertion starts from level 1.
    ///
    /// `scenario` is a deterministic fixture. `.clean` is the real home;
    /// `.unreadyWorldOverLevelMap` clears world 1, opens its map and asks for
    /// world 2, so the preparation card can be asserted from a non-home route
    /// without the network or a saved pack. `.finishedLevel` restores level 1
    /// with all three words done and reopens it; `.laterChapter` clears levels
    /// 1–40 so the map opens on chapter 5, whose tab starts off screen.
    /// `.hardHints` selects Hard mode and dismisses the coach so a spent manual
    /// hint is visible as 5 → 4. `.twoGapLevel` clears levels 1–4 and opens
    /// level 5, whose words hide two letters. All of them use the isolated save
    /// and the offline pack client.
    ///
    /// `hintInterval` is the idle hint cadence for every session the model
    /// creates. 8 s keeps the chain shorter than production without racing an
    /// ordinary UI test; `--ui-test-fast-hints` passes a quarter second for the
    /// test that exercises the automatic chain.
    static func uiTest(
        content: ContentBundle,
        scenario: UITestScenario = .clean,
        hintInterval: TimeInterval = 8
    ) -> AppModel {
        let suiteName = "letter-buckets.ui-test"
        let key = "letter-buckets.ui-test.save"
        let defaults = UserDefaults(suiteName: suiteName) ?? .standard
        defaults.removePersistentDomain(forName: suiteName)
        if let data = try? JSONEncoder().encode(SaveData.makeDefault(language: .en)) {
            defaults.set(data, forKey: key)
        }

        let progress = ProgressStore(defaults: defaults, key: key)
        switch scenario {
        case .unreadyWorldOverLevelMap:
            for level in 1...ProgressRules.maxLevel {
                progress.markLevelComplete(level: level, world: .p1, language: .en)
            }
        case .finishedLevel:
            for wordIndex in 0..<ProgressRules.wordsPerLevel {
                progress.markWordComplete(
                    level: 1,
                    wordIndex: wordIndex,
                    world: .p1,
                    language: .en
                )
            }
            progress.markLevelComplete(level: 1, world: .p1, language: .en)
        case .laterChapter:
            for level in 1...40 {
                progress.markLevelComplete(level: level, world: .p1, language: .en)
            }
        case .hardHints:
            progress.setMode(.hard)
            progress.setCoachDone(true)
        case .twoGapLevel:
            for level in 1...4 {
                progress.markLevelComplete(level: level, world: .p1, language: .en)
            }
            progress.setCoachDone(true)
        case .clean:
            break
        }

        let packRoot = FileManager.default.temporaryDirectory
            .appendingPathComponent("LetterBucketsUITestPacks", isDirectory: true)
        try? FileManager.default.removeItem(at: packRoot)

        let config = PackConfig(
            baseURL: PackConfig.liveBaseURL,
            expectedVersion: content.version
        )
        let downloads = DownloadManager(
            config: config,
            client: NoNetworkPackClient(),
            store: PackStore(root: packRoot)
        )
        let audio = AudioEngine(
            output: SilentAudioOutput(),
            voiceURL: { _, _, _ in nil }
        )
        let model = AppModel(
            content: content,
            progress: progress,
            audio: audio,
            downloads: downloads,
            hintInterval: hintInterval
        )

        switch scenario {
        case .unreadyWorldOverLevelMap:
            model.openLevelMap()
            model.openWorld(.p2)
        case .finishedLevel:
            model.openLevelMap()
            model.openLevel(1)
        case .laterChapter:
            model.openLevelMap()
        case .twoGapLevel:
            model.openLevelMap()
            model.openLevel(5)
        case .hardHints, .clean:
            break
        }
        return model
    }
}

// MARK: - Supporting types

/// The three visible world states plus the two download states. The home uses
/// this for the switcher; Task 15 reuses it in the grown-ups settings.
enum WorldAvailability: Equatable {
    case locked
    case needsDownload
    case downloading(progress: Double)
    case failed(message: String)
    case ready
}

/// Deterministic UI-test fixtures. `.clean` is the real first-launch home.
enum UITestScenario: Equatable {
    case clean
    /// World 1 cleared, world 2 unlocked but missing, with its preparation card
    /// open over the level map. Proves the card does not depend on the home.
    case unreadyWorldOverLevelMap
    /// Level 1's three words and the level itself are finished, and level 1 is
    /// reopened. Proves a restored finished level offers “Play again”.
    case finishedLevel
    /// Levels 1–40 are cleared, so the map opens on chapter 5 and its selected
    /// tab starts off the right edge of the phone-width tab row.
    case laterChapter
    /// Hard mode with the coach dismissed: a manual hint is visible as 5 → 4.
    case hardHints
    /// Levels 1–4 cleared; level 5 is open, whose words hide two letters so a
    /// wrong drag has a second empty gap to prove itself against.
    case twoGapLevel
}

/// Data carrier for the Task 12 word panel. `Identifiable` lets `RootView`
/// present it with `fullScreenCover(item:)`; the id changes only when a
/// different word is opened.
struct WordPanelState: Equatable, Identifiable {
    var level: Int
    var wordIndex: Int

    var id: String { "\(level):\(wordIndex)" }
}

/// Data carrier for the Task 13 level-complete overlay.
struct LevelCompleteState: Equatable {
    var world: WorldID
    var level: Int
}

/// The Game Center seam. Task 16 adds `GameCenterService` and conforms it to
/// this protocol; the app model and Settings already hold the injection point.
@MainActor
protocol GameCenterProviding: AnyObject {
    var isAuthenticated: Bool { get }
    func authenticate() async -> Bool
}

/// Used until Task 16 supplies the real Game Center service.
@MainActor
final class UnavailableGameCenter: GameCenterProviding {
    var isAuthenticated: Bool { false }
    func authenticate() async -> Bool { false }
}

/// A pack client that never touches the network, for deterministic UI tests.
struct NoNetworkPackClient: PackClient {
    func manifest(for pack: PackLocation) async throws -> PackManifest {
        throw PackClientError.transport(code: .notConnectedToInternet)
    }

    func file(at path: String, in pack: PackLocation) async throws -> Data {
        throw PackClientError.transport(code: .notConnectedToInternet)
    }
}

/// A silent audio output for UI tests: same engine policy, no session or files.
@MainActor
final class SilentAudioOutput: AudioOutput {
    var onVoiceEnded: (() -> Void)?
    var onSFXEnded: (() -> Void)?

    func activate() {}
    func playMusic() {}
    func stopMusic() {}
    func duckMusic() {}
    func restoreMusic() {}
    func playVoice(url: URL) { onVoiceEnded?() }
    func stopVoice() {}
    func playSFX(_ name: String) { onSFXEnded?() }
    func stopSFX() {}
    func setVolumes(_ volumes: Volumes) {}
    func setVoiceEnabled(_ enabled: Bool) {}
    func handleBackground() {}
    func handleForeground() {}
}
