import Foundation

/// Placement and word counters for one chapter.
struct ChapterMetrics: Codable, Equatable {
    var wordsCompleted: Int
    var wordsFirstTry: Int
    var wordsWithMistakes: Int
    var correctPlacements: Int
    var wrongPlacements: Int

    init(
        wordsCompleted: Int = 0,
        wordsFirstTry: Int = 0,
        wordsWithMistakes: Int = 0,
        correctPlacements: Int = 0,
        wrongPlacements: Int = 0
    ) {
        self.wordsCompleted = max(0, wordsCompleted)
        self.wordsFirstTry = min(max(0, wordsFirstTry), self.wordsCompleted)
        self.wordsWithMistakes = min(
            max(0, wordsWithMistakes),
            self.wordsCompleted - self.wordsFirstTry
        )
        self.correctPlacements = max(0, correctPlacements)
        self.wrongPlacements = max(0, wrongPlacements)
    }

    /// A word counted in both first-try and mistake buckets would be
    /// contradictory, so the mistake count yields to the completed total.
    func normalized() -> ChapterMetrics {
        ChapterMetrics(
            wordsCompleted: wordsCompleted,
            wordsFirstTry: wordsFirstTry,
            wordsWithMistakes: wordsWithMistakes,
            correctPlacements: correctPlacements,
            wrongPlacements: wrongPlacements
        )
    }
}

extension ChapterMetrics {
    init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        self.init(
            wordsCompleted: container.lenientCount(forKey: .wordsCompleted) ?? 0,
            wordsFirstTry: container.lenientCount(forKey: .wordsFirstTry) ?? 0,
            wordsWithMistakes: container.lenientCount(forKey: .wordsWithMistakes) ?? 0,
            correctPlacements: container.lenientCount(forKey: .correctPlacements) ?? 0,
            wrongPlacements: container.lenientCount(forKey: .wrongPlacements) ?? 0
        )
    }
}

/// Word and attempt totals for one world of one language, plus the same
/// counters per chapter. Totals are kept at least as large as the sum of the
/// chapters, because a hand-edited or older save may carry one without the
/// other.
struct Metrics: Codable, Equatable {
    var wordsCompleted: Int
    var wordsFirstTry: Int
    var wordsWithMistakes: Int
    var correctPlacements: Int
    var wrongPlacements: Int
    var chapters: [Int: ChapterMetrics]

    init(
        wordsCompleted: Int = 0,
        wordsFirstTry: Int = 0,
        wordsWithMistakes: Int = 0,
        correctPlacements: Int = 0,
        wrongPlacements: Int = 0,
        chapters: [Int: ChapterMetrics] = [:]
    ) {
        let clean = chapters.filterKeys(in: 1...ProgressRules.chapterCount)
        let completed = max(
            max(0, wordsCompleted),
            clean.values.reduce(0) { $0 + $1.wordsCompleted }
        )
        let firstTry = max(
            max(0, wordsFirstTry),
            clean.values.reduce(0) { $0 + $1.wordsFirstTry }
        )
        let withMistakes = max(
            max(0, wordsWithMistakes),
            clean.values.reduce(0) { $0 + $1.wordsWithMistakes }
        )

        self.wordsCompleted = completed
        self.wordsFirstTry = min(firstTry, completed)
        self.wordsWithMistakes = min(withMistakes, completed - self.wordsFirstTry)
        self.correctPlacements = max(
            max(0, correctPlacements),
            clean.values.reduce(0) { $0 + $1.correctPlacements }
        )
        self.wrongPlacements = max(
            max(0, wrongPlacements),
            clean.values.reduce(0) { $0 + $1.wrongPlacements }
        )
        self.chapters = clean
    }

    func chapter(_ chapter: Int) -> ChapterMetrics {
        chapters[chapter] ?? ChapterMetrics()
    }

    /// Adds one completed word to the totals and to its chapter. Callers only
    /// do this on the first permanent completion of a `level:word` key.
    mutating func addCompletedWord(level: Int, firstTry: Bool) {
        let chapterIndex = ProgressRules.chapter(for: level)
        var chapter = chapter(chapterIndex)

        wordsCompleted += 1
        chapter.wordsCompleted += 1
        if firstTry {
            wordsFirstTry += 1
            chapter.wordsFirstTry += 1
        } else {
            wordsWithMistakes += 1
            chapter.wordsWithMistakes += 1
        }

        chapters[chapterIndex] = chapter.normalized()
    }

    mutating func addAttempt(level: Int, correct: Bool) {
        let chapterIndex = ProgressRules.chapter(for: level)
        var chapter = chapter(chapterIndex)

        if correct {
            correctPlacements += 1
            chapter.correctPlacements += 1
        } else {
            wrongPlacements += 1
            chapter.wrongPlacements += 1
        }

        chapters[chapterIndex] = chapter.normalized()
    }
}

extension Metrics {
    init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        var chapters: [Int: ChapterMetrics] = [:]

        if let dynamic = try? container.nestedContainer(
            keyedBy: AnyCodingKey.self,
            forKey: .chapters
        ) {
            for key in dynamic.allKeys {
                guard
                    let raw = Int(key.stringValue),
                    (1...ProgressRules.chapterCount).contains(raw),
                    let chapter = try? dynamic.decode(ChapterMetrics.self, forKey: key)
                else { continue }
                chapters[raw] = chapter
            }
        }

        self.init(
            wordsCompleted: container.lenientCount(forKey: .wordsCompleted) ?? 0,
            wordsFirstTry: container.lenientCount(forKey: .wordsFirstTry) ?? 0,
            wordsWithMistakes: container.lenientCount(forKey: .wordsWithMistakes) ?? 0,
            correctPlacements: container.lenientCount(forKey: .correctPlacements) ?? 0,
            wrongPlacements: container.lenientCount(forKey: .wrongPlacements) ?? 0,
            chapters: chapters
        )
    }
}

private extension Dictionary where Key == Int, Value == ChapterMetrics {
    func filterKeys(in range: ClosedRange<Int>) -> [Int: ChapterMetrics] {
        filter { range.contains($0.key) }
    }
}
