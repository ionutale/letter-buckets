import Foundation

/// One word's puzzle definition for one level.
struct PuzzleSpec: Equatable {
    let level: Int
    let wordIndex: Int
    let word: String
    /// Hidden slot indices, ascending.
    let gaps: [Int]
    /// Extra tray letters that are not in the word, for the late bands.
    let decoys: [String]
}

/// One letter in the tray, whether it belongs to the word or is a decoy.
struct Tile: Equatable, Identifiable {
    let id: String
    let letter: String
    let isDecoy: Bool
}

/// A word puzzle in progress: which slots hold which letters, and what is
/// still in the tray.
struct PuzzleState: Equatable {
    let spec: PuzzleSpec
    var placed: [Int: String]
    var remaining: [Tile]

    /// True once every gap holds a letter.
    var isComplete: Bool {
        spec.gaps.allSatisfy { placed[$0] != nil }
    }
}

enum PlaceOutcome: Equatable {
    case placed
    case wrong
    /// The letter belongs to another gap in this word.
    case wrongWord(suggestedSlot: Int)
}

/// Builds and plays a word puzzle. Every rule here mirrors the web engine in
/// `src/lib/game/puzzle.ts`; the parity fixture in
/// `Generated/Fixtures/puzzles.json` is the oracle.
enum PuzzleEngine {
    // MARK: - Level rules

    /// How many letters a level hides. Each chapter of ten levels repeats the
    /// ramp 1, 1, 1, 1, 2, 2, 2, 3, 3, 4.
    static func gapCount(for level: Int) -> Int {
        let position = ((level - 1) % 10) + 1
        if position <= 4 { return 1 }
        if position <= 7 { return 2 }
        if position <= 9 { return 3 }
        return 4
    }

    /// The shortest word that still shows two revealed letters.
    static func minWordLength(for level: Int) -> Int {
        gapCount(for: level) + 2
    }

    // MARK: - Building

    static func build(level: Int, wordIndex: Int, word: String, language: AppLanguage) -> PuzzleSpec {
        var random = Random.Mulberry32(
            seed: Random.fnv1a32("\(language.rawValue):\(level):\(wordIndex):\(word)")
        )
        let gaps = chooseGaps(level: level, wordLength: word.count, random: &random)
        let decoyCount = level <= 30 ? 0 : level <= 40 ? 1 : 2
        let decoys = chooseDecoys(
            word: word,
            count: decoyCount,
            language: language,
            random: &random
        )

        return PuzzleSpec(level: level, wordIndex: wordIndex, word: word, gaps: gaps, decoys: decoys)
    }

    static func state(for spec: PuzzleSpec) -> PuzzleState {
        let letters = Array(spec.word)
        var tiles: [Tile] = []
        tiles.reserveCapacity(spec.gaps.count + spec.decoys.count)

        for (index, slot) in spec.gaps.enumerated() {
            tiles.append(Tile(id: "t\(index)", letter: String(letters[slot]), isDecoy: false))
        }
        for (index, letter) in spec.decoys.enumerated() {
            tiles.append(Tile(id: "t\(spec.gaps.count + index)", letter: letter, isDecoy: true))
        }

        var random = Random.Mulberry32(
            seed: Random.fnv1a32("tiles:\(spec.level):\(spec.wordIndex):\(spec.word)")
        )
        return PuzzleState(spec: spec, placed: [:], remaining: random.shuffle(tiles))
    }

    // MARK: - Playing

    static func place(_ state: PuzzleState, tileID: String, slot: Int) -> (PuzzleState, PlaceOutcome) {
        guard
            let tile = state.remaining.first(where: { $0.id == tileID }),
            state.placed[slot] == nil,
            state.spec.gaps.contains(slot)
        else {
            return (state, .wrong)
        }

        let letters = Array(state.spec.word)
        guard letters.indices.contains(slot) else { return (state, .wrong) }

        if tile.letter == String(letters[slot]) {
            var next = state
            next.placed[slot] = tile.letter
            next.remaining.removeAll { $0.id == tileID }
            return (next, .placed)
        }

        let suggestedSlot = state.spec.gaps.first {
            state.placed[$0] == nil && String(letters[$0]) == tile.letter
        }

        guard let suggestedSlot else { return (state, .wrong) }
        return (state, .wrongWord(suggestedSlot: suggestedSlot))
    }

    /// The first empty slot and the remaining tile that belongs in it.
    static func hintTarget(_ state: PuzzleState) -> (slot: Int, tileID: String)? {
        guard let slot = state.spec.gaps.first(where: { state.placed[$0] == nil }) else {
            return nil
        }

        let letters = Array(state.spec.word)
        guard
            letters.indices.contains(slot),
            let tile = state.remaining.first(where: { $0.letter == String(letters[slot]) })
        else {
            return nil
        }

        return (slot: slot, tileID: tile.id)
    }

    // MARK: - Seeded helpers

    private static func chooseGaps(
        level: Int,
        wordLength: Int,
        random: inout Random.Mulberry32
    ) -> [Int] {
        let count = min(gapCount(for: level), max(0, wordLength - 2))
        guard count > 0 else { return [] }

        let positions = Array(0..<wordLength)
        return Array(random.shuffle(positions).prefix(count)).sorted()
    }

    private static func chooseDecoys(
        word: String,
        count: Int,
        language: AppLanguage,
        random: inout Random.Mulberry32
    ) -> [String] {
        guard count > 0 else { return [] }

        var seen: Set<String> = []
        var letters: [String] = []
        for character in word {
            let letter = String(character)
            if seen.insert(letter).inserted { letters.append(letter) }
        }

        var chosen: [String] = []
        let table = confusables[language] ?? [:]

        for letter in random.shuffle(letters) {
            for candidate in random.shuffle(table[letter] ?? []) where chosen.count < count {
                if word.contains(candidate) || chosen.contains(candidate) { continue }
                chosen.append(candidate)
            }
            if chosen.count >= count { break }
        }

        if chosen.count < count {
            let fallback = random.shuffle(language.alphabet.map(String.init))
            for candidate in fallback where chosen.count < count {
                if word.contains(candidate) || chosen.contains(candidate) { continue }
                chosen.append(candidate)
            }
        }

        return Array(chosen.prefix(count))
    }

    // MARK: - Confusables

    /// Letters children hear as each other, so a decoy reads as a plausible
    /// mistake. Copied verbatim from the web engine, including Italian's
    /// shorter table.
    private static let confusables: [AppLanguage: [String: [String]]] = [
        .en: [
            "A": ["E", "O"],
            "B": ["D", "P"],
            "C": ["G", "K"],
            "D": ["B", "T"],
            "E": ["A", "I"],
            "F": ["V", "T"],
            "G": ["C", "J"],
            "H": ["N", "K"],
            "I": ["E", "L"],
            "J": ["G", "I"],
            "K": ["C", "X"],
            "L": ["I", "T"],
            "M": ["N", "W"],
            "N": ["M", "H"],
            "O": ["A", "U"],
            "P": ["B", "Q"],
            "Q": ["P", "O"],
            "R": ["N", "B"],
            "S": ["Z", "C"],
            "T": ["D", "L"],
            "U": ["V", "O"],
            "V": ["U", "F"],
            "W": ["M", "V"],
            "X": ["K", "S"],
            "Y": ["V", "I"],
            "Z": ["S", "X"]
        ],
        .it: [
            "A": ["E", "O"],
            "B": ["D", "P"],
            "C": ["G", "K"],
            "D": ["B", "T"],
            "E": ["A", "I"],
            "F": ["V", "T"],
            "G": ["C", "J"],
            "H": ["N", "K"],
            "I": ["E", "L"],
            "L": ["I", "T"],
            "M": ["N", "W"],
            "N": ["M", "H"],
            "O": ["A", "U"],
            "P": ["B", "Q"],
            "Q": ["P", "O"],
            "R": ["N", "B"],
            "S": ["Z", "C"],
            "T": ["D", "L"],
            "U": ["V", "O"],
            "V": ["U", "F"],
            "Z": ["S", "X"]
        ],
        .de: [
            "A": ["Ä", "E"],
            "Ä": ["A", "E"],
            "B": ["D", "P"],
            "C": ["G", "K"],
            "D": ["B", "T"],
            "E": ["A", "I"],
            "F": ["V", "T"],
            "G": ["C", "J"],
            "H": ["N", "K"],
            "I": ["E", "L"],
            "J": ["G", "I"],
            "K": ["C", "X"],
            "L": ["I", "T"],
            "M": ["N", "W"],
            "N": ["M", "H"],
            "O": ["Ö", "A"],
            "Ö": ["O", "U"],
            "P": ["B", "Q"],
            "Q": ["P", "O"],
            "R": ["N", "B"],
            "S": ["Z", "C"],
            "T": ["D", "L"],
            "U": ["Ü", "V"],
            "Ü": ["U", "V"],
            "V": ["U", "F"],
            "W": ["M", "V"],
            "X": ["K", "S"],
            "Y": ["V", "I"],
            "Z": ["S", "X"]
        ],
        .ro: [
            "A": ["Ă", "E"],
            "Ă": ["A", "Â"],
            "Â": ["Ă", "Î"],
            "Î": ["Â", "I"],
            "B": ["D", "P"],
            "C": ["G", "K"],
            "D": ["B", "T"],
            "E": ["A", "I"],
            "F": ["V", "T"],
            "G": ["C", "J"],
            "H": ["N", "K"],
            "I": ["Î", "E"],
            "J": ["G", "I"],
            "K": ["C", "X"],
            "L": ["I", "T"],
            "M": ["N", "W"],
            "N": ["M", "H"],
            "O": ["A", "U"],
            "P": ["B", "Q"],
            "Q": ["P", "O"],
            "R": ["N", "B"],
            "S": ["Ș", "Z"],
            "Ș": ["S", "Z"],
            "T": ["D", "L"],
            "Ț": ["T", "Z"],
            "U": ["V", "O"],
            "V": ["U", "F"],
            "W": ["M", "V"],
            "X": ["K", "S"],
            "Y": ["V", "I"],
            "Z": ["S", "X"]
        ],
        .ru: [
            "А": ["Я", "О"],
            "Б": ["В", "Ь"],
            "В": ["Б", "Ф"],
            "Г": ["Т", "П"],
            "Д": ["Т", "Л"],
            "Е": ["Ё", "Э"],
            "Ё": ["Е", "О"],
            "Ж": ["Ш", "З"],
            "З": ["С", "Ж"],
            "И": ["Й", "Ы"],
            "Й": ["И", "Н"],
            "К": ["Х", "Ж"],
            "Л": ["П", "Д"],
            "М": ["Н", "Ш"],
            "Н": ["М", "П"],
            "О": ["А", "Ё"],
            "П": ["Л", "Т"],
            "Р": ["Ф", "Ь"],
            "С": ["З", "Ш"],
            "Т": ["Г", "Д"],
            "У": ["Ф", "И"],
            "Ф": ["Р", "В"],
            "Х": ["К", "Ж"],
            "Ц": ["Ч", "Щ"],
            "Ч": ["Ц", "Ш"],
            "Ш": ["Щ", "Ж"],
            "Щ": ["Ш", "Ч"],
            "Ъ": ["Ь", "Ы"],
            "Ы": ["И", "Ъ"],
            "Ь": ["Ъ", "Б"],
            "Э": ["Е", "Ю"],
            "Ю": ["Я", "У"],
            "Я": ["А", "Ю"]
        ]
    ]
}
