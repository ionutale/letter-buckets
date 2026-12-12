import Combine
import Foundation

/// A chapter mastery badge. Badges are derived from level marks, never stored:
/// the marks only grow, so a badge cannot be recomputed into a worse state.
enum Badge: String, CaseIterable, Codable, Equatable {
    case star
    case firstTry = "firsttry"
    case noHints = "nohints"
    case helpFree = "helpfree"

    /// Presentation order in the album and on the completion card.
    static let order: [Badge] = [.star, .firstTry, .noHints, .helpFree]
}

/// The native save store: one versioned save, five languages, three worlds.
///
/// Every mutation is written to `UserDefaults` immediately and sanitised on the
/// way out. A failed write never breaks play, so writes are best-effort.
@MainActor
final class ProgressStore: ObservableObject {
    /// The production save key. The app is a new game, not a migration of the
    /// web `localStorage` save.
    static let saveKey = "letter-buckets.ios.save.v1"

    @Published private(set) var data: SaveData

    private let defaults: UserDefaults
    private let key: String

    init(defaults: UserDefaults = .standard, key: String = ProgressStore.saveKey) {
        self.defaults = defaults
        self.key = key
        self.data = SaveData.makeDefault()
        load()
    }

    // MARK: - Loading and writing

    /// Reads the save, sanitising it. Missing, unreadable, corrupt or
    /// unsupported-version data falls back to a fresh save; one damaged
    /// language falls back alone.
    func load() {
        guard let stored = storedData() else {
            data = SaveData.makeDefault()
            return
        }
        do {
            data = try JSONDecoder().decode(SaveData.self, from: stored)
        } catch {
            data = SaveData.makeDefault()
        }
    }

    /// Writes a sanitised copy. Returns `false` only when the save cannot be
    /// encoded; a storage failure is never surfaced to the player.
    @discardableResult
    func save() -> Bool {
        let sanitized = SaveData.sanitized(data)
        if sanitized != data {
            data = sanitized
        }
        guard let encoded = try? JSONEncoder().encode(sanitized) else {
            return false
        }
        defaults.set(encoded, forKey: key)
        return true
    }

    private func storedData() -> Data? {
        if let data = defaults.data(forKey: key) {
            return data
        }
        if let text = defaults.string(forKey: key) {
            return Data(text.utf8)
        }
        return nil
    }

    private func update(_ body: (inout SaveData) -> Void) {
        var copy = data
        body(&copy)
        data = copy
        save()
    }

    private func updateWorld(
        world: WorldID? = nil,
        language: AppLanguage? = nil,
        _ body: (inout WorldProgress) -> Void
    ) {
        let targetLanguage = language ?? settings.language
        let targetWorld = world ?? settings.activeWorld
        update { save in
            var locale = save[targetLanguage]
            var progress = locale[targetWorld]
            body(&progress)
            locale[targetWorld] = progress
            save[targetLanguage] = locale
        }
    }

    // MARK: - Settings

    var settings: Settings { data.settings }
    var language: AppLanguage { settings.language }
    var activeWorld: WorldID { settings.activeWorld }

    func updateSettings(_ body: (inout Settings) -> Void) {
        update { save in
            body(&save.settings)
        }
    }

    func setLanguage(_ language: AppLanguage) {
        updateSettings { $0.language = language }
    }

    func setMode(_ mode: GameMode) {
        updateSettings { $0.mode = mode }
    }

    func setMuted(_ muted: Bool) {
        updateSettings { $0.muted = muted }
    }

    func setVolumes(_ volumes: Volumes) {
        updateSettings { $0.volumes = volumes }
    }

    func setActiveWorld(_ world: WorldID) {
        updateSettings { $0.activeWorld = world }
    }

    func setVoice(_ voice: String) {
        updateSettings { $0.voice = voice }
    }

    func setCoachStepDone(_ step: CoachStep, _ done: Bool) {
        updateSettings { settings in
            if done {
                settings.coachSteps.insert(step)
            } else {
                settings.coachSteps.remove(step)
            }
        }
    }

    /// Sets every coach step at once. Used by deterministic fixtures and by the
    /// whole-coach reset; play itself dismisses one step at a time.
    func setCoachStepsDone(_ steps: Set<CoachStep>) {
        updateSettings { $0.coachSteps = steps }
    }

    // MARK: - Reading progress

    func progress(language: AppLanguage) -> LocaleProgress {
        data[language]
    }

    var progress: LocaleProgress { progress(language: settings.language) }

    func worldProgress(world: WorldID? = nil, language: AppLanguage? = nil) -> WorldProgress {
        progress(language: language ?? settings.language)[world ?? settings.activeWorld]
    }

    /// `min(50, clearedThrough + 1)` for the active world and language.
    var currentLevel: Int {
        currentLevel(world: settings.activeWorld, language: settings.language)
    }

    func currentLevel(world: WorldID, language: AppLanguage) -> Int {
        let cleared = worldProgress(world: world, language: language).clearedThrough
        return min(ProgressRules.maxLevel, cleared + 1)
    }

    /// A level is playable when it is at or before the cleared frontier.
    func isLevelOpen(_ level: Int, world: WorldID, language: AppLanguage) -> Bool {
        guard (1...ProgressRules.maxLevel).contains(level) else { return false }
        let cleared = worldProgress(world: world, language: language).clearedThrough
        return level <= cleared + 1
    }

    func isLevelOpen(_ level: Int) -> Bool {
        isLevelOpen(level, world: settings.activeWorld, language: settings.language)
    }

    /// World 1 is always open; world 2 needs world 1 cleared, and world 3
    /// needs world 2 cleared, per language.
    func isWorldUnlocked(_ world: WorldID, language: AppLanguage) -> Bool {
        switch world {
        case .p1:
            return true
        case .p2:
            return worldProgress(world: .p1, language: language).clearedThrough >= ProgressRules.maxLevel
        case .p3:
            return worldProgress(world: .p2, language: language).clearedThrough >= ProgressRules.maxLevel
        }
    }

    func isWorldUnlocked(_ world: WorldID) -> Bool {
        isWorldUnlocked(world, language: settings.language)
    }

    /// One sticker per cleared level of a world.
    func stickerLevels(world: WorldID, language: AppLanguage) -> [Int] {
        ProgressRules.stickerLevels(
            clearedThrough: worldProgress(world: world, language: language).clearedThrough
        )
    }

    var stickerLevels: [Int] {
        stickerLevels(world: settings.activeWorld, language: settings.language)
    }

    // MARK: - Words, attempts and marks

    /// Completes one word. Word totals grow only on the first permanent
    /// completion of a `level:wordIndex` key; replaying a word never inflates
    /// them. The third word clears the level.
    func markWordComplete(
        level: Int,
        wordIndex: Int,
        firstTry: Bool = true,
        world: WorldID? = nil,
        language: AppLanguage? = nil
    ) {
        guard
            (1...ProgressRules.maxLevel).contains(level),
            (0..<ProgressRules.wordsPerLevel).contains(wordIndex)
        else { return }

        updateWorld(world: world, language: language) { progress in
            guard level <= progress.clearedThrough + 1 else { return }

            let key = ProgressRules.wordKey(level: level, wordIndex: wordIndex)
            let firstCompletion = progress.unlocked[key] != true

            var words = progress.levelWords[level] ?? []
            if !words.contains(wordIndex) {
                words.append(wordIndex)
                words.sort()
                progress.levelWords[level] = words
            }

            if firstCompletion {
                progress.metrics.addCompletedWord(level: level, firstTry: firstTry)
            }
            if !firstTry {
                // Persist the evidence even if the attempt callback was missed:
                // a non-first-try word must never look clean on re-entry.
                progress.wordMistakes[key] = max(progress.wordMistakes[key] ?? 0, 1)
            }
            progress.unlocked[key] = true

            if (progress.levelWords[level] ?? []).count == ProgressRules.wordsPerLevel {
                Self.applyLevelCompletion(to: &progress, level: level)
            }
        }
    }

    /// Marks a level cleared, its chapter stamp at 10/20/30/40/50 and its
    /// first-try/no-help badges when every word qualifies.
    func markLevelComplete(
        level: Int,
        world: WorldID? = nil,
        language: AppLanguage? = nil
    ) {
        guard (1...ProgressRules.maxLevel).contains(level) else { return }
        updateWorld(world: world, language: language) { progress in
            Self.applyLevelCompletion(to: &progress, level: level)
        }
    }

    /// Counts one placement. Wrong placements also persist attempt evidence
    /// for the word, so closing and reopening a bucket cannot launder it.
    func recordAttempt(
        level: Int,
        wordIndex: Int,
        correct: Bool,
        world: WorldID? = nil,
        language: AppLanguage? = nil
    ) {
        guard
            (1...ProgressRules.maxLevel).contains(level),
            (0..<ProgressRules.wordsPerLevel).contains(wordIndex)
        else { return }

        updateWorld(world: world, language: language) { progress in
            progress.metrics.addAttempt(level: level, correct: correct)
            if !correct {
                let key = ProgressRules.wordKey(level: level, wordIndex: wordIndex)
                progress.wordMistakes[key, default: 0] += 1
            }
        }
    }

    /// Records that a manual hint was used on a level. Automatic hints never
    /// call this, so they stay free.
    func markHintUsed(
        level: Int,
        world: WorldID? = nil,
        language: AppLanguage? = nil
    ) {
        guard (1...ProgressRules.maxLevel).contains(level) else { return }
        updateWorld(world: world, language: language) { progress in
            guard !progress.hintedLevels.contains(level) else { return }
            progress.hintedLevels.append(level)
            progress.hintedLevels.sort()
        }
    }

    // MARK: - Hint budgets

    func hintsUsed(
        mode: GameMode,
        level: Int,
        world: WorldID? = nil,
        language: AppLanguage? = nil
    ) -> Int {
        guard mode != .easy, (1...ProgressRules.maxLevel).contains(level) else { return 0 }
        let key = ProgressRules.hintKey(mode: mode, chapter: ProgressRules.chapter(for: level))
        return worldProgress(world: world, language: language).hintUsage[key] ?? 0
    }

    /// Remaining manual hints for a level's chapter. Easy mode is unlimited.
    func hintsRemaining(
        mode: GameMode,
        level: Int,
        world: WorldID? = nil,
        language: AppLanguage? = nil
    ) -> Int {
        guard let budget = mode.hintsPerChapter else { return Int.max }
        guard (1...ProgressRules.maxLevel).contains(level) else { return budget }
        return max(0, budget - hintsUsed(mode: mode, level: level, world: world, language: language))
    }

    /// Spends one manual hint, keyed per mode and chapter. Returns `false`
    /// when the reserve is empty; Easy always succeeds and records no usage.
    /// A successful spend is also help evidence for the no-help badge.
    @discardableResult
    func spendHint(
        mode: GameMode,
        level: Int,
        world: WorldID? = nil,
        language: AppLanguage? = nil
    ) -> Bool {
        guard (1...ProgressRules.maxLevel).contains(level) else { return false }
        if let budget = mode.hintsPerChapter {
            guard hintsUsed(mode: mode, level: level, world: world, language: language) < budget else {
                return false
            }
        }

        updateWorld(world: world, language: language) { progress in
            if let budget = mode.hintsPerChapter {
                let key = ProgressRules.hintKey(mode: mode, chapter: ProgressRules.chapter(for: level))
                let used = progress.hintUsage[key] ?? 0
                if used < budget {
                    progress.hintUsage[key] = used + 1
                }
            }
            if !progress.hintedLevels.contains(level) {
                progress.hintedLevels.append(level)
                progress.hintedLevels.sort()
            }
        }
        return true
    }

    // MARK: - Play again and reset

    /// “Play again” clears only this level's words and attempt evidence.
    /// Permanent record — unlocked words, cleared-through, stamps, stickers and
    /// level marks — stays.
    func playAgain(
        level: Int,
        world: WorldID? = nil,
        language: AppLanguage? = nil
    ) {
        guard (1...ProgressRules.maxLevel).contains(level) else { return }
        updateWorld(world: world, language: language) { progress in
            progress.levelWords[level] = nil
            progress.wordMistakes = progress.wordMistakes.filter {
                ProgressRules.parseWordKey($0.key)?.level != level
            }
            progress.hintedLevels.removeAll { $0 == level }
        }
    }

    /// Clears the active language across all three worlds. Preferences are
    /// kept, the coach marks start again as for a fresh child, and the app
    /// returns to world 1 because worlds 2–3 are locked again.
    func reset() {
        update { save in
            save[save.settings.language] = LocaleProgress()
            save.settings.activeWorld = .p1
            save.settings.coachSteps.removeAll()
        }
    }

    // MARK: - Badges

    func badges(chapter: Int, world: WorldID, language: AppLanguage) -> [Badge] {
        guard let levels = ProgressRules.levels(inChapter: chapter) else { return [] }
        let progress = worldProgress(world: world, language: language)
        let clean = levels.allSatisfy { progress.cleanLevels.contains($0) }
        let quiet = levels.allSatisfy { progress.noHelpLevels.contains($0) }

        var badges: [Badge] = []
        if progress.chapterStamps.contains(chapter) { badges.append(.star) }
        if clean { badges.append(.firstTry) }
        if quiet { badges.append(.noHints) }
        if clean && quiet { badges.append(.helpFree) }
        return badges
    }

    func badges(chapter: Int) -> [Badge] {
        badges(chapter: chapter, world: settings.activeWorld, language: settings.language)
    }

    func newlyEarnedBadges(before: [Badge], after: [Badge]) -> [Badge] {
        Badge.order.filter { after.contains($0) && !before.contains($0) }
    }

    // MARK: - Shared level completion

    private static func applyLevelCompletion(to progress: inout WorldProgress, level: Int) {
        progress.clearedThrough = max(progress.clearedThrough, level)

        if level % ProgressRules.levelsPerChapter == 0 {
            let stamp = level / ProgressRules.levelsPerChapter
            if !progress.chapterStamps.contains(stamp) {
                progress.chapterStamps.append(stamp)
                progress.chapterStamps.sort()
            }
        }

        let words = Set(progress.levelWords[level] ?? [])
        guard words.count == ProgressRules.wordsPerLevel else { return }

        if !progress.hasMistakes(level: level), !progress.cleanLevels.contains(level) {
            progress.cleanLevels.append(level)
            progress.cleanLevels.sort()
        }
        if !progress.hintedLevels.contains(level), !progress.noHelpLevels.contains(level) {
            progress.noHelpLevels.append(level)
            progress.noHelpLevels.sort()
        }
    }
}
