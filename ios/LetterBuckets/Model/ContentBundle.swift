import Foundation

/// The decoded `content.json`: every language, world, chapter, level and word,
/// plus the narrator catalogue.
///
/// Asset fields (`plate`, `sticker`, `clue`, `audio` values) stay exactly as
/// they appear in the export. World 1 paths are relative to the bundled
/// `Content/` root and nest the world segment (`plates/p1/…`,
/// `clips/en/default/p1/…`); worlds 2–3 paths are flat and resolve against the
/// root of a downloaded pack. Nothing here derives a path from `Voice.folder`;
/// audio is always looked up with `word.audio[voice.id]`.
struct ContentBundle: Decodable {
    let version: Int
    let locales: [LocaleContent]
    let voices: [Voice]

    private let localesByLanguage: [AppLanguage: LocaleContent]
    private let worldsByLanguage: [AppLanguage: [WorldID: WorldContent]]
    private let levelsByLanguage: [AppLanguage: [WorldID: [Int: LevelContent]]]
    private let chapterNamesByLanguage: [AppLanguage: [WorldID: [Int: String]]]

    private enum CodingKeys: String, CodingKey {
        case version
        case locales
        case voices
    }

    init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        version = try container.decode(Int.self, forKey: .version)
        locales = try container.decode([LocaleContent].self, forKey: .locales)
        voices = try container.decode([Voice].self, forKey: .voices)

        localesByLanguage = try Self.indexed(locales.map { ($0.language, $0) }, named: "locale")

        var worlds: [AppLanguage: [WorldID: WorldContent]] = [:]
        var levels: [AppLanguage: [WorldID: [Int: LevelContent]]] = [:]
        var chapterNames: [AppLanguage: [WorldID: [Int: String]]] = [:]

        for locale in locales {
            worlds[locale.language] = try Self.indexed(locale.worlds.map { ($0.id, $0) }, named: "world")

            for world in locale.worlds {
                levels[locale.language, default: [:]][world.id] = try Self.indexed(
                    world.levels.map { ($0.id, $0) },
                    named: "level in \(locale.language.rawValue)/\(world.id.rawValue)"
                )
                chapterNames[locale.language, default: [:]][world.id] = try Self.indexed(
                    world.chapters.map { ($0.id, $0.name) },
                    named: "chapter in \(locale.language.rawValue)/\(world.id.rawValue)"
                )
            }
        }

        worldsByLanguage = worlds
        levelsByLanguage = levels
        chapterNamesByLanguage = chapterNames
    }

    /// Indexes by a stable id and rejects duplicates instead of trapping, so a
    /// damaged file becomes a readable `ContentError` at launch.
    private static func indexed<Key: Hashable, Value>(
        _ pairs: [(key: Key, value: Value)],
        named name: String
    ) throws -> [Key: Value] {
        var result: [Key: Value] = [:]
        result.reserveCapacity(pairs.count)

        for pair in pairs {
            guard result[pair.key] == nil else {
                throw DecodingError.dataCorrupted(
                    .init(
                        codingPath: [],
                        debugDescription: "Duplicate \(name): \(pair.key)."
                    )
                )
            }
            result[pair.key] = pair.value
        }
        return result
    }

    func locale(_ language: AppLanguage) -> LocaleContent? {
        localesByLanguage[language]
    }

    func world(_ world: WorldID, language: AppLanguage) -> WorldContent? {
        worldsByLanguage[language]?[world]
    }

    func level(world: WorldID, language: AppLanguage, level: Int) -> LevelContent? {
        levelsByLanguage[language]?[world]?[level]
    }

    func chapterName(world: WorldID, language: AppLanguage, chapter: Int) -> String? {
        chapterNamesByLanguage[language]?[world]?[chapter]
    }

    /// The narrators recorded for a language. Only Italian has alternate
    /// narrators today; other languages use the export's `default` audio key.
    func voices(for language: AppLanguage) -> [Voice] {
        voices.filter { $0.language == language }
    }
}

struct LocaleContent: Codable {
    let language: AppLanguage
    let worlds: [WorldContent]
}

struct WorldContent: Codable {
    let id: WorldID
    let chapters: [ChapterContent]
    let levels: [LevelContent]
}

struct ChapterContent: Codable {
    let id: Int
    let name: String
}

struct LevelContent: Codable {
    let id: Int
    let theme: String
    let plate: String
    let sticker: String
    let words: [WordContent]
}

struct WordContent: Codable {
    let id: String
    let word: String
    let spoken: String?
    let clue: String
    let audio: [String: String]
}

struct Voice: Codable, Identifiable {
    let id: String
    let language: AppLanguage
    let name: String
    /// Source folder from the audio exporter. Provenance only — never build a
    /// clip path from it. Use `WordContent.audio[id]` instead.
    let folder: String
    let isDefault: Bool

    private enum CodingKeys: String, CodingKey {
        case id
        case language
        case name
        case folder
        case isDefault = "default"
    }
}
