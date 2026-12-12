import Combine
import Foundation

/// One bucket in the level. A done bucket can be reopened to review the solved
/// word; a closed bucket hides it.
struct Bucket: Equatable, Identifiable {
    enum Status: Equatable {
        case closed
        case open
        case done
    }

    let index: Int
    var status: Status
    var word: String?

    var id: Int { index }
}

/// The gentle nudge the panel should animate.
enum HintAction: Equatable {
    case pulseSlot(slot: Int)
    case pulseTile(tileID: String)
    case autoPlace(tileID: String, slot: Int)
    case locked
}

/// One visit to a level: the three buckets, the open puzzle, the mistake
/// evidence and the hint chain.
///
/// The session is a snapshot of the save's attempt evidence (`wordMistakes`,
/// `hintedLevels`) and owns the level's in-memory evidence until it is reset.
/// It never writes the save; the owning screen persists the callbacks so
/// leaving, reopening and backgrounding cannot launder a mistake or a hint.
@MainActor
final class LevelSession: ObservableObject {
    // MARK: - Level

    let level: Int
    let language: AppLanguage
    let content: LevelContent

    // The play surface (word panel) observes the session directly. Without
    // these publishers a placement, a hint pulse, a wrong-word suggestion or
    // the done state only redrew when an unrelated progress write happened.
    @Published private(set) var buckets: [Bucket]
    @Published private(set) var openIndex: Int?
    @Published private(set) var word: PuzzleState?
    @Published private(set) var isLevelComplete = false

    /// 0 idle, 1 slot pulsed, 2 tile pulsed, 3 the chain stopped after an
    /// automatic placement.
    @Published private(set) var hintStep = 0
    @Published private(set) var lastHint: HintAction?

    /// Manual-hint evidence for this level. It survives closing the panel and
    /// belongs to the level, not the word.
    private(set) var hintedThisLevel: Bool

    /// Wrong placements per word index, for the life of the session. Seeded
    /// from the save and never cleared while the panel is closed.
    private(set) var wordMistakes: [Int: Int]

    // MARK: - Callbacks

    /// (level, wordIndex, firstTry)
    var onWordComplete: ((Int, Int, Bool) -> Void)?
    /// (level)
    var onLevelComplete: ((Int) -> Void)?
    /// (level, wordIndex, correct)
    var onAttempt: ((Int, Int, Bool) -> Void)?
    /// (level) — only manual hints fire this; automatic hints are free.
    var onHintUsed: ((Int) -> Void)?
    /// The caller's budget gate, mirroring the web's `canHint`. It is consulted
    /// before a manual press records evidence, spends a hint or advances the
    /// chain, so an exhausted Medium/Hard reserve cannot keep granting nudges.
    /// `nil` means unlimited (the default; the caller may still check
    /// `ProgressStore.hintsRemaining` itself).
    var canRequestHint: (() -> Bool)?

    /// Production waits 10 seconds between hint steps; tests shorten it.
    var hintInterval: TimeInterval = 10 {
        didSet {
            if word != nil {
                armHintTimer()
            }
        }
    }

    // MARK: - Private state

    private var hintTask: Task<Void, Never>?
    private var hintsPaused = false
    /// Words whose completion was already reported, including words restored
    /// as done from the save. Reopening a solved bucket must stay silent.
    private var notifiedWords: Set<Int>

    // MARK: - Building a session

    init(
        level: Int,
        language: AppLanguage,
        content: LevelContent,
        doneWords: [Int] = [],
        wordMistakes: [Int: Int] = [:],
        manualHintUsed: Bool = false
    ) {
        self.level = level
        self.language = language
        self.content = content
        self.hintedThisLevel = manualHintUsed

        let validDoneWords = Set(
            doneWords.filter { (0..<ProgressRules.wordsPerLevel).contains($0) }
        )
        self.notifiedWords = validDoneWords
        self.wordMistakes = wordMistakes.filter {
            (0..<ProgressRules.wordsPerLevel).contains($0.key) && $0.value > 0
        }

        self.buckets = content.words.enumerated().map { index, entry in
            let done = validDoneWords.contains(index)
            return Bucket(
                index: index,
                status: done ? .done : .closed,
                word: done ? entry.word : nil
            )
        }

        // A level restored with every word done is complete on entry. Without
        // this, reopening a finished level from the map shows three done buckets
        // and a 3/3 count but no “Play again”, because completion was only ever
        // derived inside `finishWord` while solving a word in this visit.
        self.isLevelComplete = !buckets.isEmpty
            && buckets.allSatisfy { $0.status == .done }
    }

    /// Restores a level from its saved world progress: completed words,
    /// per-word mistakes and manual-hint evidence.
    convenience init(
        level: Int,
        language: AppLanguage,
        content: LevelContent,
        progress: WorldProgress
    ) {
        var mistakes: [Int: Int] = [:]
        let prefix = "\(level):"
        for (key, count) in progress.wordMistakes where key.hasPrefix(prefix) {
            guard
                let wordIndex = ProgressRules.parseWordKey(key)?.wordIndex,
                ProgressRules.parseWordKey(key)?.level == level
            else { continue }
            mistakes[wordIndex] = count
        }

        self.init(
            level: level,
            language: language,
            content: content,
            doneWords: progress.levelWords[level] ?? [],
            wordMistakes: mistakes,
            manualHintUsed: progress.hintedLevels.contains(level)
        )
    }

    // MARK: - Buckets

    func openBucket(_ index: Int) {
        guard content.words.indices.contains(index) else { return }
        cancelHintTimer()
        openIndex = index
        hintStep = 0
        lastHint = nil

        let entry = content.words[index]
        let spec = PuzzleEngine.build(
            level: level,
            wordIndex: index,
            word: entry.word,
            language: language
        )

        if buckets[index].status == .done {
            word = solvedState(for: spec)
            return
        }

        buckets[index].status = .open
        word = PuzzleEngine.state(for: spec)
        armHintTimer()
    }

    func closeWord() {
        cancelHintTimer()
        openIndex = nil
        word = nil
        hintStep = 0
        lastHint = nil
    }

    /// Places a tray tile. A wrong attempt is remembered per word and reported
    /// through `onAttempt`; the word's completion is reported once.
    @discardableResult
    func place(tileID: String, slot: Int) -> PlaceOutcome {
        guard let state = word, let index = openIndex else {
            return .wrong
        }

        // A solved word is review-only. Ignore stray placements without
        // recording attempt evidence against a word that is already done.
        guard !state.isComplete else {
            return .wrong
        }

        let (next, outcome) = PuzzleEngine.place(state, tileID: tileID, slot: slot)
        word = next
        hintStep = 0
        lastHint = nil

        guard outcome == .placed else {
            wordMistakes[index, default: 0] += 1
            onAttempt?(level, index, false)
            armHintTimer()
            return outcome
        }

        onAttempt?(level, index, true)

        if next.isComplete {
            finishWord(index)
        } else {
            armHintTimer()
        }

        return outcome
    }

    /// The mistake count for one word, whether seen this visit or restored
    /// from the save.
    func mistakeCount(forWord index: Int) -> Int {
        wordMistakes[index] ?? 0
    }

    // MARK: - Hints

    /// A manual hint. The caller's `canRequestHint` budget gate runs first; a
    /// denied press leaves the evidence, callbacks and chain untouched. On an
    /// accepted press the caller's `onHintUsed` handler spends exactly one
    /// manual hint. A deliberate press is an interaction, so it restarts the
    /// chain after an automatic placement.
    @discardableResult
    func requestHint() -> HintAction? {
        guard openIndex != nil, word != nil else { return nil }
        guard canRequestHint?() ?? true else { return nil }

        // A deliberate press is an interaction: restart the chain after an
        // automatic placement before asking what the next nudge is.
        if hintStep >= 3 {
            hintStep = 0
            lastHint = nil
        }
        guard nextHintAction() != .locked else { return nil }

        hintedThisLevel = true
        onHintUsed?(level)
        return advanceHint()
    }

    /// Any real interaction restarts the idle chain and re-arms its timer.
    func noteInteraction() {
        guard openIndex != nil, word != nil, word?.isComplete == false else { return }
        hintStep = 0
        lastHint = nil
        armHintTimer()
    }

    /// Backgrounding stops idle hints without losing evidence.
    func pauseHints() {
        hintsPaused = true
        cancelHintTimer()
    }

    /// Foregrounding resumes the chain from whichever step it had reached.
    func resumeHints() {
        hintsPaused = false
        armHintTimer()
    }

    /// Clears this level's own evidence and in-memory play. The save's world
    /// progress is untouched; the owning screen calls Play again separately.
    func reset() {
        cancelHintTimer()
        buckets = buckets.map { bucket in
            Bucket(index: bucket.index, status: .closed, word: nil)
        }
        openIndex = nil
        word = nil
        isLevelComplete = false
        hintStep = 0
        lastHint = nil
        hintsPaused = false
        notifiedWords.removeAll()
        wordMistakes.removeAll()
        hintedThisLevel = false
    }

    // MARK: - Completion

    private func finishWord(_ index: Int) {
        cancelHintTimer()
        buckets[index].status = .done
        buckets[index].word = content.words[index].word

        guard !notifiedWords.contains(index) else { return }
        notifiedWords.insert(index)
        onWordComplete?(level, index, mistakeCount(forWord: index) == 0)

        if !isLevelComplete, buckets.allSatisfy({ $0.status == .done }) {
            isLevelComplete = true
            onLevelComplete?(level)
        }
    }

    // MARK: - Hint chain

    private func nextHintAction() -> HintAction {
        guard let state = word, openIndex != nil else { return .locked }
        guard let target = PuzzleEngine.hintTarget(state) else { return .locked }

        switch hintStep {
        case 0:
            return .pulseSlot(slot: target.slot)
        case 1:
            return .pulseTile(tileID: target.tileID)
        case 2:
            return .autoPlace(tileID: target.tileID, slot: target.slot)
        default:
            return .locked
        }
    }

    @discardableResult
    private func advanceHint() -> HintAction {
        let action = nextHintAction()
        lastHint = action

        switch action {
        case let .pulseSlot(slot):
            hintStep = 1
            armHintTimer()
            return .pulseSlot(slot: slot)

        case let .pulseTile(tileID):
            hintStep = 2
            armHintTimer()
            return .pulseTile(tileID: tileID)

        case let .autoPlace(tileID, slot):
            hintStep = 3
            cancelHintTimer()
            // The placement is a real play: it can complete the word. Its own
            // timer is replaced so the chain stops until the next interaction.
            _ = place(tileID: tileID, slot: slot)
            hintStep = 3
            lastHint = .autoPlace(tileID: tileID, slot: slot)
            cancelHintTimer()
            return .autoPlace(tileID: tileID, slot: slot)

        case .locked:
            hintStep = 3
            cancelHintTimer()
            return .locked
        }
    }

    private func armHintTimer() {
        cancelHintTimer()
        guard !hintsPaused, openIndex != nil, word != nil, hintStep < 3 else { return }

        let interval = max(0, hintInterval)
        hintTask = Task { [weak self] in
            try? await Task.sleep(nanoseconds: UInt64(interval * 1_000_000_000))
            guard !Task.isCancelled, let self else { return }
            self.advanceHint()
        }
    }

    private func cancelHintTimer() {
        hintTask?.cancel()
        hintTask = nil
    }

    private func solvedState(for spec: PuzzleSpec) -> PuzzleState {
        var state = PuzzleEngine.state(for: spec)
        let letters = Array(spec.word)
        for slot in spec.gaps where state.placed[slot] == nil {
            guard letters.indices.contains(slot) else { continue }
            let letter = String(letters[slot])
            guard let tile = state.remaining.first(where: { $0.letter == letter }) else { continue }
            state = PuzzleEngine.place(state, tileID: tile.id, slot: slot).0
        }
        // A solved word is review-only: the tray has no tiles left, decoys
        // included. The web reference empties it too.
        state.remaining = []
        return state
    }
}
