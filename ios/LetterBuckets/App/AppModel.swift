import Combine
import Foundation
import SwiftUI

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
    /// Light on a placed tile, soft on a wrong one, success on a level.
    let haptics: HapticsProviding
    /// Capture-only: hide the status bar and home indicator on the route and
    /// on the word-panel cover. Always false in live launches.
    let hidesSystemUI: Bool

    // MARK: - Navigation and play state

    @Published private(set) var route: AppRoute = .home
    @Published private(set) var activeWorld: WorldID

    /// The level currently on the play screen. Task 11 mounts the level screen;
    /// the session is already wired to the progress callbacks below.
    @Published private(set) var session: LevelSession?

    /// Task 12 opens the word panel by setting this. `nil` means closed.
    @Published var wordPanel: WordPanelState?

    /// Task 13 shows the level-complete overlay by setting this. Only a fresh
    /// third-word completion fills it (R38); a level restored with its words
    /// done stays on the level screen with Play again.
    @Published var levelComplete: LevelCompleteState?

    /// The world whose preparation/download card is on screen.
    @Published private(set) var downloadCardWorld: WorldID?

    /// A grown-ups App Review preview: worlds 2–3 can be opened when their pack
    /// is ready even though the child unlock gate is still closed. The flag
    /// never writes `clearedThrough` and is cleared on any ordinary route.
    @Published private(set) var previewingWorld: WorldID?

    /// A completion that happened while the word panel was still open. The
    /// overlay waits for the panel to close, matching the web (the panel is a
    /// full-screen cover above the route, so the overlay cannot be visible yet).
    private var pendingLevelComplete: LevelCompleteState?

    /// `true` while a completion card is shown or waiting for the word panel to
    /// close. The level screen must not pull VoiceOver focus back to a bucket
    /// in that case: the completion card owns focus.
    var isCompletionPresentedOrPending: Bool {
        levelComplete != nil || pendingLevelComplete != nil
    }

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
        hintInterval: TimeInterval = 10,
        hidesSystemUI: Bool = false,
        haptics: HapticsProviding? = nil
    ) {
        self.content = content
        self.progress = progress
        self.audio = audio
        self.downloads = downloads
        self.gameCenter = gameCenter
        self.hintInterval = hintInterval
        self.hidesSystemUI = hidesSystemUI
        self.haptics = haptics ?? Haptics()

        // R62: the narrator catalogue is the generated content, not a second
        // hard-coded list in the save layer. Repair a stale or hand-edited id
        // before it reaches a pack lookup or the audio engine.
        let bundledNarrators = content.voices(for: .it)
        if !bundledNarrators.contains(where: { $0.id == progress.settings.voice }) {
            progress.setVoice(
                bundledNarrators.first(where: \.isDefault)?.id ?? Settings.defaultVoice
            )
        }

        // A save from a dev build can name a parked language. This release
        // opens in English but keeps the parked language's progress dictionary
        // intact for a future update.
        let savedLanguage = progress.settings.language
        let storedLanguage = savedLanguage.released
        if storedLanguage != savedLanguage {
            progress.setLanguage(storedLanguage)
        }

        // A save can name a world that is locked in the current language or
        // whose pack was deleted outside the app. Never open the home on a
        // world whose art is missing.
        let storedWorld = progress.settings.activeWorld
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
        L10n.setLanguage(storedLanguage)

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
        if let gameCenter {
            gameCenter.objectWillChange
                .sink { [weak self] _ in self?.objectWillChange.send() }
                .store(in: &cancellables)
        }
    }

    // MARK: - Current level and counts

    var language: AppLanguage { progress.settings.language.released }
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

    /// The active world and language's saved progress. The Word Book, album and
    /// progress screens read this instead of reaching into the save.
    var worldProgress: WorldProgress {
        progress.worldProgress(world: activeWorld, language: language)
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
            ?? L10n.format("chapter_n", chapter)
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
        Self.assetURL(
            for: relativePath,
            world: world ?? activeWorld,
            language: language,
            voice: progress.settings.voice,
            downloads: downloads
        )
    }

    /// The one world-aware asset seam shared by images and audio. World 1 reads
    /// the bundled `Content/` folder; worlds 2–3 read a ready downloaded pack.
    /// A missing path is `nil`, never a guessed fallback.
    static func assetURL(
        for relativePath: String,
        world: WorldID,
        language: AppLanguage,
        voice: String,
        downloads: DownloadManager,
        bundle: Bundle = .main
    ) -> URL? {
        if world == .p1 {
            return ContentLoader.assetURL(for: relativePath, in: bundle)
        }
        return downloads.localURL(
            for: relativePath,
            world: world,
            language: language,
            voice: packVoice(language: language, voice: voice)
        )
    }

    /// The clip URL for one word and narrator in a world. The narrator key is
    /// looked up first; non-Italian voices fall back to the export's `default`
    /// key. The path then goes through the same world-aware seam as the images.
    static func wordClipURL(
        for word: WordContent,
        world: WorldID,
        language: AppLanguage,
        voice: String,
        downloads: DownloadManager,
        bundle: Bundle = .main
    ) -> URL? {
        guard let path = word.audio[voice] ?? word.audio["default"] else { return nil }
        return assetURL(
            for: path,
            world: world,
            language: language,
            voice: voice,
            downloads: downloads,
            bundle: bundle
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
        guard progress.isWorldUnlocked(world, language: language)
            || previewingWorld == world
        else {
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

    /// App Review's grown-ups “Preview world” action. It opens a ready world's
    /// level map without writing `clearedThrough`, unlocking anything or
    /// changing the saved active world. The child-facing world switch and every
    /// level-unlock rule stay exactly as they are; only a grown-up who has
    /// already downloaded the pack can take this path.
    func previewWorld(_ world: WorldID) {
        guard world != .p1 else { return }
        guard downloads.isReady(world: world, language: language, voice: packVoice) else {
            downloadCardWorld = world
            return
        }
        leaveLevelIfActive()
        downloadCardWorld = nil
        activeWorld = world
        previewingWorld = world
        audio.startMusic()
        route = .levelMap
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
        pendingLevelComplete = nil
        session = makeSession(level: level, world: activeWorld)
        route = .level(world: activeWorld, level: level)
    }

    /// Leaves the grown-ups preview and puts the child back on the always-ready
    /// world 1. Called by every ordinary route so a preview never strands the
    /// home on a locked, download-gated world. The preview's music stops here so
    /// it never leaks into the normal route.
    private func endPreview() {
        guard previewingWorld != nil else { return }
        previewingWorld = nil
        audio.stopMusic()
        if activeWorld != .p1 {
            activeWorld = .p1
        }
    }

    /// Opens the map only when the active world is playable. If its pack became
    /// unready after launch (a narrator or language change, or a deleted pack),
    /// the preparation card is the destination — never a map over missing art.
    /// Play, the Levels shelf, the level's back action and any later caller share
    /// this gate.
    func openLevelMap() {
        endPreview()
        leaveLevelIfActive()
        guard activeWorld == .p1 || availability(of: activeWorld) == .ready else {
            downloadCardWorld = activeWorld
            return
        }
        route = .levelMap
    }

    func openWordBook() {
        endPreview()
        leaveLevelIfActive()
        route = .wordBook
    }

    func openAlbum() {
        endPreview()
        leaveLevelIfActive()
        route = .album
    }

    func openProgress() {
        endPreview()
        leaveLevelIfActive()
        route = .progress
    }

    func openSettings() {
        endPreview()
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
            if previewingWorld != nil, activeWorld != .p1,
               downloads.isReady(world: activeWorld, language: language, voice: packVoice) {
                // Stay in the preview: back from a preview level returns to its
                // map rather than the child's home gate.
                route = .levelMap
            } else {
                route = .home
                endPreview()
                openLevelMap()
            }
        case .levelMap, .wordBook, .album, .progress, .settings:
            endPreview()
            route = .home
        }
    }

    private func activate(_ world: WorldID) {
        endPreview()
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
        pendingLevelComplete = nil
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
            word: session.content.words[index],
            world: activeWorld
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
        pendingLevelComplete = nil
        progress.playAgain(level: current.level, world: activeWorld, language: language)
        session = makeSession(level: current.level, world: activeWorld)
    }

    // MARK: - Word panel

    /// The panel's close action. The cover dismisses by clearing the carrier,
    /// so close is always `closeWord()` + `wordPanel = nil` — never `goBack()`,
    /// which would leave the level and drop the session.
    ///
    /// A level finished in this visit is deferred while the panel is open, so
    /// closing the panel is the moment its overlay appears (the web shows the
    /// card only once `openIndex == nil`).
    func closeWordPanel() {
        session?.closeWord()
        audio.stopVoice()
        wordPanel = nil
        if let pendingLevelComplete {
            presentCompletion(pendingLevelComplete)
        }
    }

    /// The panel's speaker button. The clip path lives in `WordContent.audio`,
    /// resolved by the engine; the view never builds a bundle or pack path.
    func hearWord() {
        guard
            let session,
            let index = session.openIndex,
            session.content.words.indices.contains(index)
        else { return }
        playWord(session.content.words[index])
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

    /// Whether one coach card has already been dismissed. The two cards are
    /// independent: the bucket card never suppresses the panel card.
    func isCoachStepDone(_ step: CoachStep) -> Bool {
        progress.settings.coachSteps.contains(step)
    }

    /// Dismisses one coach card. “How to play” in Settings replays both cards
    /// from a static sheet without resetting this save.
    func dismissCoach(_ step: CoachStep) {
        progress.setCoachStepDone(step, true)
    }

    /// A manual hint can advance only an unfinished word with budget left.
    /// The panel's lightbulb, its disabled state and its accessibility value
    /// all share this one rule.
    func canRequestHint(level: Int, isWordComplete: Bool) -> Bool {
        guard !isWordComplete else { return false }
        return hintsRemaining(level: level) > 0
    }

    // MARK: - Completion

    /// The primary action after a level. The next level inside the world, or —
    /// on the last level — the next world when its pack is ready, its
    /// preparation card when it is not, and the Word Book after world 3.
    func nextAction(for state: LevelCompleteState) -> CompletionAction {
        if state.level < ProgressRules.maxLevel {
            return .nextLevel(state.level + 1)
        }

        switch state.world {
        case .p1:
            return nextWorldAction(.p2)
        case .p2:
            return nextWorldAction(.p3)
        case .p3:
            return .wordBook
        }
    }

    private func nextWorldAction(_ world: WorldID) -> CompletionAction {
        availability(of: world) == .ready ? .nextWorld(world) : .prepareWorld(world)
    }

    /// The overlay's primary action. Every route funnels through the existing
    /// readiness gates, so a level-50 jump never opens a map over missing art.
    /// The completion marks are already in the save; nothing here writes them
    /// again.
    func advanceLevelComplete() {
        guard let state = levelComplete else { return }
        levelComplete = nil

        switch nextAction(for: state) {
        case let .nextLevel(next):
            openLevel(next)

        case let .nextWorld(world):
            openWorld(world)
            if activeWorld == world {
                openLevel(1)
            }

        case let .prepareWorld(world):
            // RootView draws the card above the level; starting the download
            // here matches the web's post-completion "queue the next package".
            downloadCardWorld = world
            Task { [weak self] in
                await self?.ensureWorldReady(world)
            }

        case .wordBook:
            openWordBook()
        }
    }

    /// The overlay's secondary action: back to the map, like the web's
    /// “Back to levels”. The level is left through the same readiness gate as
    /// Play, so a world whose pack vanished shows its preparation card.
    func dismissLevelComplete() {
        levelComplete = nil
        goBack()
    }

    /// Plays one of the three solved words from the completion card. The clip
    /// is resolved from the level content, not from the (now closed) session.
    func hearCompletedWord(_ wordIndex: Int, of state: LevelCompleteState) {
        guard
            let level = content.level(
                world: state.world,
                language: language,
                level: state.level
            ),
            level.words.indices.contains(wordIndex)
        else { return }

        playWord(level.words[wordIndex], world: state.world)
    }

    /// Plays one word from the Word Book. A saved word has no session, so the
    /// clip is resolved from the level content exactly like a level bucket's.
    func hearWord(level: Int, wordIndex: Int) {
        guard
            let levelContent = content.level(
                world: activeWorld,
                language: language,
                level: level
            ),
            levelContent.words.indices.contains(wordIndex)
        else { return }

        playWord(levelContent.words[wordIndex])
    }

    /// The one place a word's audio is handed to the engine. All speakers
    /// (panel, completion card, Word Book) use the active voice and language,
    /// and the world whose bundle or pack owns the clip.
    private func playWord(_ word: WordContent, world: WorldID? = nil) {
        audio.playVoice(
            language: language,
            voice: progress.settings.voice,
            word: word,
            world: world ?? activeWorld
        )
    }

    /// A fresh third-word completion (never a restored level): the level marks
    /// are already written by the session callbacks, so this only assembles the
    /// overlay's presentation data. The level cue is deliberately not played
    /// here — the solved word's clip starts 0.7 s later and would cut it off;
    /// `presentCompletion` plays it once the word panel (and its voice) is gone.
    private func handleLevelComplete(
        level: Int,
        world: WorldID,
        badgesBefore: [Badge]
    ) {
        let chapter = ProgressRules.chapter(for: level)
        let levelContent = content.level(world: world, language: language, level: level)
        let badgesAfter = progress.badges(
            chapter: chapter,
            world: world,
            language: language
        )
        let stamp = level % ProgressRules.levelsPerChapter == 0
            ? level / ProgressRules.levelsPerChapter
            : nil

        let state = LevelCompleteState(
            world: world,
            level: level,
            words: levelContent?.words.map(\.word) ?? [],
            stickerPath: levelContent?.sticker,
            stamp: stamp,
            badges: progress.newlyEarnedBadges(before: badgesBefore, after: badgesAfter),
            isFinal: world == .p3 && level == ProgressRules.maxLevel
        )

        // The spec starts the next world's pack when the previous world's
        // level 50 is cleared, not only when the overlay's Next is tapped. The
        // completed level is already in the save, so the world is unlocked.
        if level == ProgressRules.maxLevel, let next = world.next {
            Task { [weak self] in
                await self?.ensureWorldReady(next)
            }
        }

        if wordPanel == nil {
            presentCompletion(state)
        } else {
            pendingLevelComplete = state
        }
    }

    /// The single point where the completion card becomes visible. It runs
    /// after the word panel has closed (so its voice is stopped) and plays the
    /// level flourish there, with no clip overlapping it.
    private func presentCompletion(_ state: LevelCompleteState) {
        pendingLevelComplete = nil
        levelComplete = state
        audio.playSFX("level-complete")
    }

    // MARK: - Downloads

    /// One scene-phase hook for the app. Audio follows its own mute/duck policy;
    /// downloads pause on the way out and resume on the way back, so a pack can
    /// never sit half done behind a row that still says “needs preparing”.
    func handleScenePhase(_ phase: ScenePhase) {
        audio.handleScenePhase(phase)
        switch phase {
        case .active:
            Task { await downloads.resume() }
        case .inactive, .background:
            downloads.suspend()
        @unknown default:
            break
        }
    }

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

    // MARK: - Game Center

    /// The save shaped for achievement evaluation. One cleared-level total per
    /// world per language and one completed-word total per language; the
    /// catalog picks any language for chapters/worlds and the best single
    /// language for milestones.
    var achievementProgress: AchievementProgress {
        var clearedLevels: [AppLanguage: [WorldID: Int]] = [:]
        var wordsCompleted: [AppLanguage: Int] = [:]

        for language in AppLanguage.allCases {
            let locale = progress.progress(language: language)
            var perWorld: [WorldID: Int] = [:]
            var words = 0
            for world in WorldID.allCases {
                let worldProgress = locale[world]
                perWorld[world] = worldProgress.clearedThrough
                words += worldProgress.metrics.wordsCompleted
            }
            clearedLevels[language] = perWorld
            wordsCompleted[language] = words
        }

        return AchievementProgress(
            clearedLevels: clearedLevels,
            wordsCompleted: wordsCompleted
        )
    }

    /// Silent authentication at launch, then a mirror of any progress already
    /// saved on this device. Never presents the sign-in view.
    @discardableResult
    func startGameCenter() async -> Bool {
        guard let gameCenter else { return false }

        let authenticated = await gameCenter.authenticate()
        if authenticated {
            await gameCenter.report(progress: achievementProgress)
        }
        return authenticated
    }

    /// The grown-ups action: signed in, open the achievements screen; signed
    /// out, present the explicit sign-in path. The service follows GameKit's
    /// persistent auth callback, so its status updates after a system sign-in.
    func presentGameCenterAchievements() async {
        guard let gameCenter else { return }
        await gameCenter.present()
        // R70: an explicit sign-in through the system screen must mirror the
        // local progress immediately, not wait for the next completion.
        if gameCenter.isAuthenticated {
            await gameCenter.report(progress: achievementProgress)
        }
    }

    /// Fire-and-forget after a word or level completion. Reporting can never
    /// block play and never throws; the service drops failures.
    private func reportAchievements() {
        guard let gameCenter, gameCenter.isAuthenticated else { return }
        let snapshot = achievementProgress
        Task {
            await gameCenter.report(progress: snapshot)
        }
    }

    // MARK: - Settings

    /// The Italian narrators exported with the content. This catalogue is the
    /// one source for the picker and for repairing a saved voice id.
    var narratorVoices: [Voice] { content.voices(for: .it) }

    var volumes: Volumes { progress.settings.volumes }

    /// Sound settings apply to the engine first, then persist, exactly like
    /// `setMuted`. The three channels live in the save's one `Volumes` value.
    func setVolumes(_ volumes: Volumes) {
        audio.setVolumes(volumes)
        progress.setVolumes(volumes)
    }

    /// Plays a short Italian sample for a narrator without changing the
    /// selection. The narrator rows only exist for Italian and preview the
    /// first word of the current level, matching the spec.
    ///
    /// A world 2–3 pack contains exactly the narrator it was downloaded for. If
    /// the auditioned narrator's clip is not in the active pack, play the
    /// bundled world-1 clip instead of resolving into a pack path that is not
    /// there — an audition must never be silent.
    func previewNarrator(_ voice: String) {
        let activeLevel = content.level(world: activeWorld, language: .it, level: currentLevel)
        let fallbackLevel = content.level(world: .p1, language: .it, level: 1)

        if activeWorld != .p1,
           let word = activeLevel?.words.first,
           previewClipExists(for: word, world: activeWorld, voice: voice) {
            audio.playVoice(language: .it, voice: voice, word: word, world: activeWorld)
            return
        }

        let word = (activeWorld == .p1 ? activeLevel : fallbackLevel)?.words.first
            ?? fallbackLevel?.words.first
        guard let word else { return }
        audio.playVoice(language: .it, voice: voice, word: word, world: .p1)
    }

    /// Whether the auditioned narrator's clip for `word` is actually on disk in
    /// `world`, through the same world-aware seam the engine uses.
    private func previewClipExists(for word: WordContent, world: WorldID, voice: String) -> Bool {
        guard let path = word.audio[voice] ?? word.audio["default"] else { return false }
        return Self.assetURL(
            for: path,
            world: world,
            language: .it,
            voice: voice,
            downloads: downloads
        ) != nil
    }

    /// Settings' “Download all worlds”: world 2 and world 3 for the active
    /// language and narrator. World 1 ships in the bundle and is skipped.
    func downloadAllWorlds() async {
        await downloads.downloadAllWorlds(language: language, voice: packVoice)
    }

    /// One world from the grown-ups download list. This is deliberately a
    /// pre-download: worlds 2–3 stay locked until world 1 is finished, so it
    /// must not share `ensureWorldReady`'s unlock gate. Level and map entry
    /// still go through `openWorld`/`openLevelMap`, which keep that gate.
    func downloadWorld(_ world: WorldID) async {
        guard world != .p1 else { return }
        await downloads.ensurePack(world: world, language: language, voice: packVoice)
    }

    /// The raw pack state for a world, for the grown-ups download list. The
    /// home uses `availability(of:)`, which also applies the unlock and world 1
    /// rules.
    func packStatus(for world: WorldID) -> PackStatus {
        downloads.status(world: world, language: language, voice: packVoice)
    }

    /// “How to play” opens a static in-app sheet (`HowToPlayView`) that repeats
    /// both coach steps on any save; it deliberately does not route the child
    /// into level 1. The old replay entry point was unreachable and is gone.
    func setLanguage(_ language: AppLanguage) {
        let language = language.released
        L10n.setLanguage(language)
        progress.setLanguage(language)
        downloads.retranslateFailures()
        downloadCardWorld = nil
        endPreview()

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

        // R30: an Italian world 2–3 pack is per narrator, so a switch can leave
        // the active world without its clips. Prepare the new narrator's pack
        // for that world; world 1 is bundled for every narrator and is a no-op.
        guard language == .it, activeWorld != .p1 else { return }
        let world = activeWorld
        Task { [weak self] in
            await self?.ensureWorldReady(world)
        }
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
        pendingLevelComplete = nil
        downloadCardWorld = nil
        endPreview()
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

        // The overlay reports only badges this level just completed. Badges are
        // chapter-wide and are written at level completion, so the snapshot
        // taken when the session opens is the "before" state for its callback.
        let badgesBefore = progress.badges(
            chapter: ProgressRules.chapter(for: level),
            world: world,
            language: language
        )

        session.onAttempt = { [weak self] level, wordIndex, correct in
            guard let self else { return }
            self.haptics.play(correct ? .tilePlaced : .wrongPlacement)
            self.progress.recordAttempt(
                level: level,
                wordIndex: wordIndex,
                correct: correct,
                world: world,
                language: language
            )
        }
        session.onWordComplete = { [weak self] level, wordIndex, firstTry in
            guard let self else { return }
            self.progress.markWordComplete(
                level: level,
                wordIndex: wordIndex,
                firstTry: firstTry,
                world: world,
                language: language
            )
            self.reportAchievements()
        }
        session.onLevelComplete = { [weak self] level in
            guard let self else { return }
            self.progress.markLevelComplete(
                level: level,
                world: world,
                language: language
            )
            self.haptics.play(.levelComplete)
            self.handleLevelComplete(
                level: level,
                world: world,
                badgesBefore: badgesBefore
            )
            self.reportAchievements()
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
        let config = PackConfig(
            baseURL: PackConfig.liveBaseURL,
            expectedVersion: content.version
        )
        let downloads = DownloadManager(
            config: config,
            client: URLSessionPackClient(baseURL: config.baseURL)
        )
        // SFX and music always ship in the bundle; word clips are resolved per
        // world, so world 2–3 voice plays from the ready pack instead of
        // looking for a flat pack path in the app bundle.
        let clipURL: AVAudioOutput.ClipURLResolver = { path in
            ContentLoader.assetURL(for: path, in: .main)
        }
        let audio = AudioEngine(
            output: AVAudioOutput(clipURL: clipURL),
            voiceURL: { language, voice, word, world in
                wordClipURL(
                    for: word,
                    world: world,
                    language: language,
                    voice: voice,
                    downloads: downloads
                )
            }
        )
        let gameCenter = GameCenterService(client: GameKitGameCenterClient())
        return AppModel(
            content: content,
            progress: ProgressStore(),
            audio: audio,
            downloads: downloads,
            gameCenter: gameCenter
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
    /// level 5, whose words hide two letters. `.chapterTen` finishes levels 1–9
    /// cleanly and without hints and opens level 10, so its overlay can prove
    /// the chapter stamp and the four new badges. `.collected` finishes levels
    /// 1–12 with one mistaken word and one recorded attempt per word, so the
    /// Word Book, album and progress screens have fixed counts. All of them use
    /// the isolated save and the offline pack client.
    ///
    /// `hintInterval` is the idle hint cadence for every session the model
    /// creates. 8 s keeps the chain shorter than production without racing an
    /// ordinary UI test; `--ui-test-fast-hints` passes a quarter second for the
    /// test that exercises the automatic chain.
    static func uiTest(
        content: ContentBundle,
        scenario: UITestScenario = .clean,
        language: AppLanguage = .en,
        hintInterval: TimeInterval = 8,
        hidesSystemUI: Bool = false
    ) -> AppModel {
        let suiteName = "letter-buckets.ui-test"
        let key = "letter-buckets.ui-test.save"
        let defaults = UserDefaults(suiteName: suiteName) ?? .standard
        defaults.removePersistentDomain(forName: suiteName)
        if let data = try? JSONEncoder().encode(SaveData.makeDefault(language: language)) {
            defaults.set(data, forKey: key)
        }

        let progress = ProgressStore(defaults: defaults, key: key)
        switch scenario {
        case .unreadyWorldOverLevelMap:
            for level in 1...ProgressRules.maxLevel {
                progress.markLevelComplete(level: level, world: .p1, language: language)
            }
        case .finishedLevel:
            for wordIndex in 0..<ProgressRules.wordsPerLevel {
                progress.markWordComplete(
                    level: 1,
                    wordIndex: wordIndex,
                    world: .p1,
                    language: language
                )
            }
            progress.markLevelComplete(level: 1, world: .p1, language: language)
        case .laterChapter:
            for level in 1...40 {
                progress.markLevelComplete(level: level, world: .p1, language: language)
            }
        case .hardHints:
            progress.setMode(.hard)
            progress.setCoachStepsDone(CoachStep.all)
        case .twoGapLevel:
            for level in 1...4 {
                progress.markLevelComplete(level: level, world: .p1, language: language)
            }
            progress.setCoachStepsDone(CoachStep.all)
        case .chapterTen, .screenshot, .screenshotComplete:
            for level in 1...9 {
                for wordIndex in 0..<ProgressRules.wordsPerLevel {
                    progress.recordAttempt(
                        level: level,
                        wordIndex: wordIndex,
                        correct: true,
                        world: .p1,
                        language: language
                    )
                    progress.markWordComplete(
                        level: level,
                        wordIndex: wordIndex,
                        world: .p1,
                        language: language
                    )
                }
                progress.markLevelComplete(level: level, world: .p1, language: language)
            }
            progress.setCoachStepsDone(CoachStep.all)
        case .screenshotAlbum:
            // The album is the “after level 10” image: chapter 1 is complete,
            // with its stamp and all four badges, matching the completion card.
            for level in 1...10 {
                for wordIndex in 0..<ProgressRules.wordsPerLevel {
                    progress.recordAttempt(
                        level: level,
                        wordIndex: wordIndex,
                        correct: true,
                        world: .p1,
                        language: language
                    )
                    progress.markWordComplete(
                        level: level,
                        wordIndex: wordIndex,
                        world: .p1,
                        language: language
                    )
                }
                progress.markLevelComplete(level: level, world: .p1, language: language)
            }
            progress.setCoachStepsDone(CoachStep.all)
        case .longWord:
            for level in 1...8 {
                progress.markLevelComplete(level: level, world: .p1, language: language)
            }
            progress.setCoachStepsDone(CoachStep.all)
        case .readyWorldTwo, .readyWorlds:
            break
        case .collected:
            // Twelve finished levels = 36 words and 12 stickers. One word on
            // level 12 is solved after a wrong placement, so the progress
            // screen has a mistake to count. Every word records one correct
            // placement (36) and level 12 records one wrong (1): 97% accuracy.
            for level in 1...12 {
                for wordIndex in 0..<ProgressRules.wordsPerLevel {
                    progress.recordAttempt(
                        level: level,
                        wordIndex: wordIndex,
                        correct: true,
                        world: .p1,
                        language: language
                    )
                    let isMistake = level == 12 && wordIndex == 0
                    if isMistake {
                        progress.recordAttempt(
                            level: level,
                            wordIndex: wordIndex,
                            correct: false,
                            world: .p1,
                            language: language
                        )
                    }
                    progress.markWordComplete(
                        level: level,
                        wordIndex: wordIndex,
                        firstTry: !isMistake,
                        world: .p1,
                        language: language
                    )
                }
                progress.markLevelComplete(level: level, world: .p1, language: language)
            }
            progress.setCoachStepsDone(CoachStep.all)
        case .settings:
            // Italian has twelve finished levels (36 words) and English three
            // (9 words), so SettingsTests can switch language, prove the home
            // counts follow it, and reset only the active language.
            for level in 1...12 {
                for wordIndex in 0..<ProgressRules.wordsPerLevel {
                    progress.markWordComplete(
                        level: level,
                        wordIndex: wordIndex,
                        world: .p1,
                        language: .it
                    )
                }
                progress.markLevelComplete(level: level, world: .p1, language: .it)
            }
            for level in 1...3 {
                for wordIndex in 0..<ProgressRules.wordsPerLevel {
                    progress.markWordComplete(
                        level: level,
                        wordIndex: wordIndex,
                        world: .p1,
                        language: .en
                    )
                }
                progress.markLevelComplete(level: level, world: .p1, language: .en)
            }
            progress.setCoachStepsDone(CoachStep.all)
        case .clean:
            break
        }

        let packRoot = FileManager.default.temporaryDirectory
            .appendingPathComponent("LetterBucketsUITestPacks", isDirectory: true)
        try? FileManager.default.removeItem(at: packRoot)

        let store = PackStore(root: packRoot)
        switch scenario {
        case .readyWorldTwo:
            Self.writeUITestPack(
                world: .p2,
                content: content,
                language: language,
                store: store
            )
        case .readyWorlds:
            for world in [WorldID.p2, .p3] {
                Self.writeUITestPack(
                    world: world,
                    content: content,
                    language: language,
                    store: store
                )
            }
        default:
            break
        }

        let config = PackConfig(
            baseURL: PackConfig.liveBaseURL,
            expectedVersion: content.version
        )
        let downloads = DownloadManager(
            config: config,
            client: NoNetworkPackClient(),
            store: store
        )
        let audio = AudioEngine(
            output: SilentAudioOutput(),
            voiceURL: { _, _, _, _ in nil }
        )
        let model = AppModel(
            content: content,
            progress: progress,
            audio: audio,
            downloads: downloads,
            hintInterval: hintInterval,
            hidesSystemUI: hidesSystemUI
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
        case .chapterTen:
            model.openLevelMap()
            model.openLevel(10)
        case .screenshotComplete:
            // A finished chapter-1 run with level 10's real words, sticker and
            // chapter stamp. The overlay is presented directly: App Store
            // screenshots must not depend on a hint-chain playthrough.
            model.openLevelMap()
            model.openLevel(10)
            if let levelContent = model.levelContent(10) {
                model.levelComplete = LevelCompleteState(
                    world: .p1,
                    level: 10,
                    words: levelContent.words.map(\.word),
                    stickerPath: levelContent.sticker,
                    stamp: 1,
                    badges: Badge.order,
                    isFinal: false
                )
            }
        case .longWord:
            model.openLevelMap()
            model.openLevel(9)
        case .hardHints, .clean, .collected, .settings, .screenshot, .screenshotAlbum,
             .readyWorldTwo, .readyWorlds:
            break
        }
        return model
    }

    /// Writes a ready pack for one world for the UI-test download/preview paths.
    /// The bytes do not need to decode: the test asserts the review route and
    /// the ready row, and the app's UI-test audio output is silent.
    private static func writeUITestPack(
        world: WorldID,
        content: ContentBundle,
        language: AppLanguage,
        store: PackStore
    ) {
        guard
            let level = content.level(world: world, language: language, level: 1),
            let word = level.words.first
        else { return }

        let voice = packVoice(language: language, voice: Settings.defaultVoice)
        guard let clip = word.audio[voice] ?? word.audio["default"] else { return }
        let assets = [
            level.plate: Data("ui-test-plate".utf8),
            word.clue: Data("ui-test-clue".utf8),
            clip: Data("ui-test-clip".utf8),
        ]
        let manifest = PackManifest(
            version: content.version,
            world: world.rawValue,
            language: language.rawValue,
            voice: voice,
            totalBytes: assets.values.reduce(0) { $0 + $1.count },
            files: assets.keys.sorted().map { path in
                PackFile(path: path, bytes: assets[path]!.count, sha256: "")
            }
        )
        let pack = PackLocation(world: world, language: language, voice: voice)
        for (path, data) in assets {
            try? store.write(data, to: path, in: pack)
        }
        try? store.writeManifest(manifest, for: pack)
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
    /// Levels 1–9 finished cleanly and without hints, with level 10 open. Its
    /// completion closes chapter 1: the overlay must show the stamp and the
    /// four newly earned chapter badges without nine levels of hand play.
    case chapterTen
    /// Levels 1–12 finished, 36 words and 12 stickers, with one mistake and one
    /// recorded placement per word. Gives the Word Book, album and progress
    /// screens fixed counts to assert.
    case collected
    /// Italian levels 1–12 and English levels 1–3 finished, so Settings can
    /// switch language, reset the active language and prove the other languages
    /// keep their own progress.
    case settings
    /// Levels 1–8 finished and level 9 open, whose second word is the 8-letter
    /// SAUCEPAN. Proves the letter row and tray fit a 320 pt phone width.
    case longWord
    /// Levels 1–9 finished and level 10 as the current level, but the app stays
    /// on the home so the screenshot test can navigate through every store
    /// screen. Used only by the App Store screenshot set.
    case screenshot
    /// The screenshot save with level 10 open and its fresh-completion card
    /// presented directly, so the completion screen needs no playthrough.
    case screenshotComplete
    /// Levels 1–10 finished, staying on the home. The album screenshot opens
    /// this save so the last image shows the same completed chapter, stamp and
    /// badges as the level-complete image.
    case screenshotAlbum
    /// A clean English save with a ready world-2 pack, for the grown-ups
    /// “Preview world 2” review path.
    case readyWorldTwo
    /// A clean English save with world-2 and world-3 packs already on disk, so
    /// the download screen can prove its “All worlds ready” state is real and
    /// not a no-op “Download again”.
    case readyWorlds
}

/// Data carrier for the Task 12 word panel. `Identifiable` lets `RootView`
/// present it with `fullScreenCover(item:)`; the id changes only when a
/// different word is opened.
struct WordPanelState: Equatable, Identifiable {
    var level: Int
    var wordIndex: Int

    var id: String { "\(level):\(wordIndex)" }
}

/// Data carrier for the Task 13 level-complete overlay. It is filled only by a
/// fresh third-word completion; a level restored as finished never creates one.
struct LevelCompleteState: Equatable {
    var world: WorldID
    var level: Int
    /// The level's three words, in bucket order.
    var words: [String] = []
    /// The export-relative sticker path, resolved through `assetURL`.
    var stickerPath: String?
    /// 1…5 when the level closes a chapter (10/20/30/40/50), otherwise `nil`.
    var stamp: Int?
    /// Badges this completion earned for the chapter, in `Badge.order`.
    var badges: [Badge] = []
    /// World 3's level 50: the primary action is the Word Book.
    var isFinal = false
}

/// The primary action after a level. `.nextWorld` is only chosen when the
/// world's pack is already on the device; otherwise the card prepares it.
enum CompletionAction: Equatable {
    case nextLevel(Int)
    case nextWorld(WorldID)
    case prepareWorld(WorldID)
    case wordBook
}

/// The Game Center seam. `GameCenterService` is the shipping implementation;
/// the app model and Settings hold only this protocol, and the service's
/// published authentication state is forwarded through `AppModel`.
@MainActor
protocol GameCenterProviding: AnyObject, ObservableObject
where ObjectWillChangePublisher == ObservableObjectPublisher {
    var isAuthenticated: Bool { get }
    func authenticate() async -> Bool
    func report(progress: AchievementProgress) async
    func present() async
}

/// Used when no Game Center service is injected (unit and UI tests, and any
/// future build without the capability).
@MainActor
final class UnavailableGameCenter: GameCenterProviding {
    var isAuthenticated: Bool { false }
    func authenticate() async -> Bool { false }
    func report(progress: AchievementProgress) async {}
    func present() async {}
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
