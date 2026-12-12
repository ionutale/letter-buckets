import Foundation

// MARK: - Rules

/// The save schema's fixed sizes and level/chapter arithmetic. One place so a
/// sanitizer, the session and the UI all agree on the frontier.
enum ProgressRules {
    static let maxLevel = 50
    static let wordsPerLevel = 3
    static let chapterCount = 5
    static let levelsPerChapter = 10

    /// Chapters are one-based and clamped to 1…5.
    static func chapter(for level: Int) -> Int {
        min(chapterCount, max(1, (max(1, level) + levelsPerChapter - 1) / levelsPerChapter))
    }

    /// The canonical storage key for one word: `level:wordIndex`.
    static func wordKey(level: Int, wordIndex: Int) -> String {
        "\(level):\(wordIndex)"
    }

    /// Parses `level:wordIndex`, accepting aliases such as `01:0` and rejecting
    /// anything outside the playable range.
    static func parseWordKey(_ text: String) -> (level: Int, wordIndex: Int)? {
        let parts = text.split(separator: ":", omittingEmptySubsequences: false)
        guard
            parts.count == 2,
            let level = Int(parts[0]),
            let wordIndex = Int(parts[1]),
            (1...maxLevel).contains(level),
            (0..<wordsPerLevel).contains(wordIndex)
        else { return nil }
        return (level, wordIndex)
    }

    /// The canonical manual-hint key: `mode:chapter`.
    static func hintKey(mode: GameMode, chapter: Int) -> String {
        "\(mode.rawValue):\(chapter)"
    }

    /// Parses `mode:chapter`, dropping unknown modes and chapters.
    static func parseHintKey(_ text: String) -> (mode: GameMode, chapter: Int)? {
        let parts = text.split(separator: ":", omittingEmptySubsequences: false)
        guard
            parts.count == 2,
            let mode = GameMode(rawValue: String(parts[0])),
            let chapter = Int(parts[1]),
            (1...chapterCount).contains(chapter)
        else { return nil }
        return (mode, chapter)
    }

    /// The ten levels a chapter owns, or `nil` outside 1…5.
    static func levels(inChapter chapter: Int) -> ClosedRange<Int>? {
        guard (1...chapterCount).contains(chapter) else { return nil }
        let start = (chapter - 1) * levelsPerChapter + 1
        return start...(start + levelsPerChapter - 1)
    }

    /// One sticker per cleared level; nothing is stored for them.
    static func stickerLevels(clearedThrough: Int) -> [Int] {
        let cleared = min(max(0, clearedThrough), maxLevel)
        guard cleared > 0 else { return [] }
        return Array(1...cleared)
    }
}

// MARK: - Small value types

/// Easy, Medium or Hard. The mode changes only the manual hint reserve.
enum GameMode: String, Codable, CaseIterable, Identifiable {
    case easy
    case medium
    case hard

    var id: String { rawValue }

    /// Manual hints per chapter. `nil` means unlimited.
    var hintsPerChapter: Int? {
        switch self {
        case .easy: nil
        case .medium: 15
        case .hard: 5
        }
    }
}

/// The first-run coach cards, tracked independently: dismissing the level's
/// bucket card must not hide the word panel's tile card, and vice versa.
enum CoachStep: String, CaseIterable, Codable, Hashable {
    case bucket
    case panel

    static let all: Set<CoachStep> = Set(allCases)
}

/// The three independent volume channels, each 0…1.
struct Volumes: Codable, Equatable {
    var music: Double
    var voice: Double
    var sfx: Double

    static let full = Volumes(music: 1, voice: 1, sfx: 1)

    init(music: Double, voice: Double, sfx: Double) {
        self.music = Self.clamp(music)
        self.voice = Self.clamp(voice)
        self.sfx = Self.clamp(sfx)
    }

    func clamped() -> Volumes {
        Volumes(music: music, voice: voice, sfx: sfx)
    }

    private static func clamp(_ value: Double) -> Double {
        guard value.isFinite else { return 1 }
        return min(1, max(0, value))
    }
}

extension Volumes {
    init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        self.init(
            music: container.lenientDouble(forKey: .music) ?? 1,
            voice: container.lenientDouble(forKey: .voice) ?? 1,
            sfx: container.lenientDouble(forKey: .sfx) ?? 1
        )
    }
}

/// The player's preferences. Progress is deliberately kept out: resetting a
/// language must not lose language, narrator, mode, mute or the volumes.
struct Settings: Codable, Equatable {
    static let defaultVoice = "narratrice"
    /// Mirrors the five narrators exported by `scripts/voices.json`.
    static let voiceIDs: Set<String> = ["narratrice", "chiara", "marco", "lucia", "giovane"]

    var language: AppLanguage
    var mode: GameMode
    var muted: Bool
    var volumes: Volumes
    var activeWorld: WorldID
    var voice: String
    /// The coach cards this child has dismissed. Saved as a set so each step
    /// stands alone; a legacy save's single `coachDone` becomes both steps.
    var coachSteps: Set<CoachStep>

    enum CodingKeys: String, CodingKey {
        case language
        case mode
        case muted
        case volumes
        case activeWorld
        case voice
        case coachSteps
    }

    /// The pre-split key, read only to migrate old saves.
    private enum LegacyCodingKeys: String, CodingKey {
        case coachDone
    }

    init(
        language: AppLanguage = .systemDefault(),
        mode: GameMode = .easy,
        muted: Bool = false,
        volumes: Volumes = .full,
        activeWorld: WorldID = .p1,
        voice: String = Settings.defaultVoice,
        coachSteps: Set<CoachStep> = []
    ) {
        self.language = language
        self.mode = mode
        self.muted = muted
        self.volumes = volumes.clamped()
        self.activeWorld = activeWorld
        self.voice = Settings.voiceIDs.contains(voice) ? voice : Settings.defaultVoice
        self.coachSteps = coachSteps
    }
}

extension Settings {
    init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        let fallback = Settings()

        // A save written before the split has one `coachDone` flag and no
        // `coachSteps` key. Treat it as both steps so the cards do not return.
        let coachSteps: Set<CoachStep>
        if container.contains(.coachSteps) {
            let raw = (try? container.decodeIfPresent([String].self, forKey: .coachSteps)) ?? nil
            coachSteps = Set((raw ?? []).compactMap(CoachStep.init(rawValue:)))
        } else {
            let legacy = try decoder.container(keyedBy: LegacyCodingKeys.self)
            coachSteps = legacy.lenientBool(forKey: .coachDone) == true ? CoachStep.all : []
        }

        self.init(
            language: container.lenientValue(AppLanguage.self, forKey: .language) ?? fallback.language,
            mode: container.lenientValue(GameMode.self, forKey: .mode) ?? fallback.mode,
            muted: container.lenientBool(forKey: .muted) ?? fallback.muted,
            volumes: container.lenientValue(Volumes.self, forKey: .volumes) ?? fallback.volumes,
            activeWorld: container.lenientValue(WorldID.self, forKey: .activeWorld) ?? fallback.activeWorld,
            voice: container.lenientString(forKey: .voice) ?? fallback.voice,
            coachSteps: coachSteps
        )
    }
}

// MARK: - Progress

/// One world's progress for one language. Every mark list only ever grows;
/// attempt evidence (`wordMistakes`, `hintedLevels`) is cleared by Play again
/// or Reset.
struct WorldProgress: Codable, Equatable {
    var clearedThrough: Int
    var levelWords: [Int: [Int]]
    /// `level:wordIndex` → ever completed. Permanent through Play again.
    var unlocked: [String: Bool]
    var chapterStamps: [Int]
    /// Levels finished with every word on the first try.
    var cleanLevels: [Int]
    /// Levels finished without a manual hint.
    var noHelpLevels: [Int]
    /// Manual hints used, keyed `mode:chapter`.
    var hintUsage: [String: Int]
    /// Wrong placements, keyed `level:wordIndex`. Attempt evidence.
    var wordMistakes: [String: Int]
    /// Levels where a manual hint was pressed. Attempt evidence.
    var hintedLevels: [Int]
    var metrics: Metrics

    init(
        clearedThrough: Int = 0,
        levelWords: [Int: [Int]] = [:],
        unlocked: [String: Bool] = [:],
        chapterStamps: [Int] = [],
        cleanLevels: [Int] = [],
        noHelpLevels: [Int] = [],
        hintUsage: [String: Int] = [:],
        wordMistakes: [String: Int] = [:],
        hintedLevels: [Int] = [],
        metrics: Metrics = Metrics()
    ) {
        self.clearedThrough = clearedThrough
        self.levelWords = levelWords
        self.unlocked = unlocked
        self.chapterStamps = chapterStamps
        self.cleanLevels = cleanLevels
        self.noHelpLevels = noHelpLevels
        self.hintUsage = hintUsage
        self.wordMistakes = wordMistakes
        self.hintedLevels = hintedLevels
        self.metrics = metrics
    }

    func completedWords(level: Int) -> [Int] {
        levelWords[level] ?? []
    }

    func hasMistakes(level: Int) -> Bool {
        wordMistakes.contains { key, count in
            count > 0 && ProgressRules.parseWordKey(key)?.level == level
        }
    }
}

extension WorldProgress {
    init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        let cleared = min(
            max(0, container.lenientCount(forKey: .clearedThrough) ?? 0),
            ProgressRules.maxLevel
        )

        var levelWords: [Int: [Int]] = [:]
        if let dynamic = try? container.nestedContainer(
            keyedBy: AnyCodingKey.self,
            forKey: .levelWords
        ) {
            for key in dynamic.allKeys {
                guard
                    let level = Int(key.stringValue),
                    (1...ProgressRules.maxLevel).contains(level),
                    let values = try? dynamic.decode([LenientInt].self, forKey: key)
                else { continue }
                let words = Set(
                    values.compactMap(\.value).filter { (0..<ProgressRules.wordsPerLevel).contains($0) }
                )
                if !words.isEmpty {
                    // Aliases such as `01` and `1` are the same level; merge
                    // them instead of letting the last key win.
                    levelWords[level, default: []].append(contentsOf: words)
                    levelWords[level] = Set(levelWords[level] ?? []).sorted()
                }
            }
        }

        var unlocked: [String: Bool] = [:]
        if let dynamic = try? container.nestedContainer(
            keyedBy: AnyCodingKey.self,
            forKey: .unlocked
        ) {
            for key in dynamic.allKeys {
                guard
                    (try? dynamic.decode(Bool.self, forKey: key)) == true,
                    let parsed = ProgressRules.parseWordKey(key.stringValue)
                else { continue }
                unlocked[ProgressRules.wordKey(level: parsed.level, wordIndex: parsed.wordIndex)] = true
            }
        }

        var hintedLevels: [Int] = []
        var hintUsage: [String: Int] = [:]
        if let dynamic = try? container.nestedContainer(
            keyedBy: AnyCodingKey.self,
            forKey: .hintUsage
        ) {
            for key in dynamic.allKeys {
                guard let parsed = ProgressRules.parseHintKey(key.stringValue) else { continue }
                // A known mode/chapter with a corrupt count still exists; keep
                // the key at zero rather than hiding the spend key entirely.
                let raw = (try? dynamic.decode(LenientInt.self, forKey: key)) ?? LenientInt(value: nil)
                hintUsage[ProgressRules.hintKey(mode: parsed.mode, chapter: parsed.chapter)] =
                    max(0, raw.value ?? 0)
            }
        }

        var wordMistakes: [String: Int] = [:]
        if let dynamic = try? container.nestedContainer(
            keyedBy: AnyCodingKey.self,
            forKey: .wordMistakes
        ) {
            for key in dynamic.allKeys {
                guard let parsed = ProgressRules.parseWordKey(key.stringValue) else { continue }
                let raw = (try? dynamic.decode(LenientInt.self, forKey: key)) ?? LenientInt(value: nil)
                let canonical = ProgressRules.wordKey(level: parsed.level, wordIndex: parsed.wordIndex)
                wordMistakes[canonical] = max(
                    wordMistakes[canonical] ?? 0,
                    max(0, raw.value ?? 0)
                )
            }
        }

        let stamps = Set(
            container.lenientInts(forKey: .chapterStamps).filter {
                (1...ProgressRules.chapterCount).contains($0) && $0 * ProgressRules.levelsPerChapter <= cleared
            }
        )
        let cleanLevels = Self.marks(
            container.lenientInts(forKey: .cleanLevels),
            through: cleared
        )
        let noHelpLevels = Self.marks(
            container.lenientInts(forKey: .noHelpLevels),
            through: cleared
        )
        // A hint may be used on the level currently being played, which is one
        // past the cleared frontier.
        hintedLevels = Self.marks(
            container.lenientInts(forKey: .hintedLevels),
            through: min(ProgressRules.maxLevel, cleared + 1)
        )

        self.init(
            clearedThrough: cleared,
            levelWords: levelWords,
            unlocked: unlocked,
            chapterStamps: stamps.sorted(),
            cleanLevels: cleanLevels,
            noHelpLevels: noHelpLevels,
            hintUsage: hintUsage,
            wordMistakes: wordMistakes,
            hintedLevels: hintedLevels,
            metrics: container.lenientValue(Metrics.self, forKey: .metrics) ?? Metrics()
        )
    }

    /// Unique, in-range levels at or before `through`, sorted.
    private static func marks(_ levels: [Int], through: Int) -> [Int] {
        Set(levels.filter { (1...ProgressRules.maxLevel).contains($0) && $0 <= through }).sorted()
    }
}

/// One language's progress across the three worlds.
struct LocaleProgress: Codable, Equatable {
    var worlds: [String: WorldProgress]

    init(worlds: [String: WorldProgress] = [:]) {
        self.worlds = worlds
        for world in WorldID.allCases where self.worlds[world.rawValue] == nil {
            self.worlds[world.rawValue] = WorldProgress()
        }
    }

    subscript(world: WorldID) -> WorldProgress {
        get { worlds[world.rawValue] ?? WorldProgress() }
        set { worlds[world.rawValue] = newValue }
    }
}

extension LocaleProgress {
    init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        var worlds: [String: WorldProgress] = [:]

        if let dynamic = try? container.nestedContainer(
            keyedBy: AnyCodingKey.self,
            forKey: .worlds
        ) {
            for world in WorldID.allCases {
                guard let key = AnyCodingKey(stringValue: world.rawValue) else { continue }
                if let decoded = try? dynamic.decode(WorldProgress.self, forKey: key) {
                    worlds[world.rawValue] = decoded
                }
            }
        }

        self.init(worlds: worlds)
    }
}

// MARK: - Save

/// The whole native save. A new, versioned schema — not a migration of the
/// web `localStorage` save.
struct SaveData: Codable, Equatable {
    static let currentVersion = 1

    var version: Int
    var settings: Settings
    var locales: [String: LocaleProgress]

    init(
        version: Int = SaveData.currentVersion,
        settings: Settings = Settings(),
        locales: [String: LocaleProgress] = [:]
    ) {
        self.version = version
        self.settings = settings
        self.locales = locales
    }

    /// A complete save for every shipped language, at level 1.
    static func makeDefault(language: AppLanguage = .systemDefault()) -> SaveData {
        var locales: [String: LocaleProgress] = [:]
        for language in AppLanguage.allCases {
            locales[language.rawValue] = LocaleProgress()
        }
        return SaveData(settings: Settings(language: language), locales: locales)
    }

    /// Repairs a save by round-tripping it through the lenient decoders. Used
    /// on load and before every write, so a hand-edited value never survives.
    static func sanitized(_ data: SaveData) -> SaveData {
        guard
            let encoded = try? JSONEncoder().encode(data),
            let decoded = try? JSONDecoder().decode(SaveData.self, from: encoded)
        else { return data }
        return decoded
    }

    subscript(language: AppLanguage) -> LocaleProgress {
        get { locales[language.rawValue] ?? LocaleProgress() }
        set { locales[language.rawValue] = newValue }
    }
}

extension SaveData {
    init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        guard
            let version = container.lenientCount(forKey: .version),
            version == SaveData.currentVersion
        else {
            throw DecodingError.dataCorrupted(
                .init(codingPath: [], debugDescription: "Unsupported save version.")
            )
        }

        var locales: [String: LocaleProgress] = [:]
        if let dynamic = try? container.nestedContainer(
            keyedBy: AnyCodingKey.self,
            forKey: .locales
        ) {
            for language in AppLanguage.allCases {
                guard let key = AnyCodingKey(stringValue: language.rawValue) else { continue }
                if let decoded = try? dynamic.decode(LocaleProgress.self, forKey: key) {
                    locales[language.rawValue] = decoded
                }
            }
        }

        self.init(
            version: SaveData.currentVersion,
            settings: container.lenientValue(Settings.self, forKey: .settings) ?? Settings(),
            locales: locales
        )
        // Every shipped language must exist, even when its stored value was
        // corrupt or absent; a bad locale falls back alone.
        for language in AppLanguage.allCases where self.locales[language.rawValue] == nil {
            self.locales[language.rawValue] = LocaleProgress()
        }
    }
}

// MARK: - Lenient decoding

/// A coding key for the dynamic dictionaries in the save (`levelWords`,
/// `hintUsage`, `wordMistakes`, `chapters`, `worlds`, `locales`).
struct AnyCodingKey: CodingKey {
    let stringValue: String
    let intValue: Int?

    init?(stringValue: String) {
        self.stringValue = stringValue
        self.intValue = Int(stringValue)
    }

    init?(intValue: Int) {
        self.stringValue = String(intValue)
        self.intValue = intValue
    }
}

/// Decodes a number written as an integer, a double or a numeric string and
/// reports `nil` for anything else. Used inside arrays, where one bad entry
/// must not lose the whole list.
struct LenientInt: Decodable {
    let value: Int?

    init(value: Int?) {
        self.value = value
    }

    init(from decoder: Decoder) {
        guard let container = try? decoder.singleValueContainer() else {
            value = nil
            return
        }
        if let int = try? container.decode(Int.self) {
            value = int
        } else if let double = try? container.decode(Double.self), double.isFinite {
            value = Int(double.rounded(.towardZero))
        } else if let text = try? container.decode(String.self) {
            value = Int(text)
        } else {
            value = nil
        }
    }
}

extension KeyedDecodingContainer {
    /// A tolerant integer: accepts `4`, `4.8` (floored) and `"4"`.
    func lenientCount(forKey key: Key) -> Int? {
        if let value = (try? decodeIfPresent(Int.self, forKey: key)) ?? nil {
            return value
        }
        if let value = (try? decodeIfPresent(Double.self, forKey: key)) ?? nil, value.isFinite {
            return Int(value.rounded(.towardZero))
        }
        if let text = (try? decodeIfPresent(String.self, forKey: key)) ?? nil {
            return Int(text)
        }
        return nil
    }

    func lenientDouble(forKey key: Key) -> Double? {
        if let value = (try? decodeIfPresent(Double.self, forKey: key)) ?? nil, value.isFinite {
            return value
        }
        if let value = (try? decodeIfPresent(Int.self, forKey: key)) ?? nil {
            return Double(value)
        }
        if let text = (try? decodeIfPresent(String.self, forKey: key)) ?? nil {
            return Double(text)
        }
        return nil
    }

    func lenientBool(forKey key: Key) -> Bool? {
        if let value = (try? decodeIfPresent(Bool.self, forKey: key)) ?? nil {
            return value
        }
        if let value = lenientCount(forKey: key) {
            return value != 0
        }
        return nil
    }

    func lenientString(forKey key: Key) -> String? {
        (try? decodeIfPresent(String.self, forKey: key)) ?? nil
    }

    func lenientValue<T: Decodable>(_ type: T.Type, forKey key: Key) -> T? {
        (try? decodeIfPresent(type, forKey: key)) ?? nil
    }

    /// Integers from an array, dropping entries that are not numeric.
    func lenientInts(forKey key: Key) -> [Int] {
        guard let values = (try? decodeIfPresent([LenientInt].self, forKey: key)) ?? nil else {
            return []
        }
        return values.compactMap(\.value)
    }
}
