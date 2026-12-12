import XCTest
@testable import LetterBuckets

/// Attempt evidence and the hint chain. A session is one visit to a level: it
/// remembers the mistakes made and a manual hint for as long as the child is
/// in the level, even when the word panel closes and reopens or the app is
/// backgrounded.
@MainActor
final class SessionTests: XCTestCase {
    // MARK: - Fixtures

    private func makeContent(level: Int, words: [String]) -> LevelContent {
        LevelContent(
            id: level,
            theme: "Test \(level)",
            plate: "p1/plate-\(level).webp",
            sticker: "p1/sticker-\(level).webp",
            words: words.enumerated().map { index, word in
                WordContent(
                    id: "\(level)-\(index)",
                    word: word,
                    spoken: nil,
                    clue: "p1/clue-\(level)-\(index).webp",
                    audio: [:]
                )
            }
        )
    }

    /// A short notice so the asynchronous hint chain stays deterministic.
    private func makeSession(
        level: Int = 1,
        words: [String] = ["CAT", "DOG", "SUN"],
        progress: WorldProgress = WorldProgress()
    ) -> LevelSession {
        let session = LevelSession(
            level: level,
            language: .en,
            content: makeContent(level: level, words: words),
            progress: progress
        )
        session.hintInterval = 0.05
        return session
    }

    private func solveCurrentWord(_ session: LevelSession) {
        guard let state = session.word else { return }
        for slot in state.spec.gaps where state.placed[slot] == nil {
            let letter = String(Array(state.spec.word)[slot])
            guard let tile = session.word?.remaining.first(where: { $0.letter == letter }) else {
                continue
            }
            _ = session.place(tileID: tile.id, slot: slot)
        }
    }

    /// A tile that does not belong in the first empty gap of the open word.
    private func wrongMove(in session: LevelSession) -> (tileID: String, slot: Int)? {
        guard let state = session.word else { return nil }
        for slot in state.spec.gaps where state.placed[slot] == nil {
            let needed = String(Array(state.spec.word)[slot])
            if let tile = state.remaining.first(where: { $0.letter != needed }) {
                return (tile.id, slot)
            }
        }
        return nil
    }

    private func isPulseSlot(_ action: HintAction?) -> Bool {
        guard case .some(.pulseSlot) = action else { return false }
        return true
    }

    private func isPulseTile(_ action: HintAction?) -> Bool {
        guard case .some(.pulseTile) = action else { return false }
        return true
    }

    private func isAutoPlace(_ action: HintAction?) -> Bool {
        guard case .some(.autoPlace) = action else { return false }
        return true
    }

    private func waitUntil(
        timeout: TimeInterval = 2,
        _ condition: @MainActor () -> Bool
    ) async -> Bool {
        let deadline = Date().addingTimeInterval(timeout)
        while Date() < deadline {
            if condition() { return true }
            try? await Task.sleep(nanoseconds: 5_000_000)
        }
        return condition()
    }

    // MARK: - Buckets

    func testStartsWithThreeClosedBuckets() {
        let session = makeSession()

        XCTAssertEqual(session.level, 1)
        XCTAssertEqual(session.buckets.count, 3)
        XCTAssertEqual(session.buckets.map(\.status), [.closed, .closed, .closed])
        XCTAssertNil(session.openIndex)
        XCTAssertNil(session.word)
        XCTAssertFalse(session.isLevelComplete)
        XCTAssertFalse(session.hintedThisLevel)
        XCTAssertEqual(session.wordMistakes, [:])
    }

    func testOpeningABucketBuildsTheWordPuzzle() {
        let session = makeSession()
        session.openBucket(0)

        XCTAssertEqual(session.openIndex, 0)
        XCTAssertEqual(session.word?.spec.word, "CAT")
        XCTAssertEqual(session.buckets[0].status, .open)
        XCTAssertEqual(session.buckets[0].word, nil)
    }

    func testInvalidBucketIndexIsIgnored() {
        let session = makeSession()
        session.openBucket(7)

        XCTAssertNil(session.openIndex)
        XCTAssertNil(session.word)
        XCTAssertEqual(session.buckets.map(\.status), [.closed, .closed, .closed])
    }

    func testCompletingAWordFiresOnceAndMarksTheBucketDone() {
        let session = makeSession()
        var completions: [(level: Int, word: Int, firstTry: Bool)] = []
        session.onWordComplete = { level, word, firstTry in
            completions.append((level, word, firstTry))
        }

        session.openBucket(0)
        solveCurrentWord(session)

        XCTAssertEqual(session.buckets[0].status, .done)
        XCTAssertEqual(session.buckets[0].word, "CAT")
        XCTAssertEqual(completions.count, 1)
        XCTAssertEqual(completions.first?.level, 1)
        XCTAssertEqual(completions.first?.word, 0)
        XCTAssertEqual(completions.first?.firstTry, true)

        // Reviewing the solved bucket must not report the word a second time.
        session.closeWord()
        session.openBucket(0)
        solveCurrentWord(session)
        XCTAssertEqual(completions.count, 1)
    }

    func testCompletingTheThirdWordCompletesTheLevelOnce() {
        let session = makeSession()
        var completedLevels: [Int] = []
        session.onLevelComplete = { completedLevels.append($0) }

        for index in [0, 1, 2] {
            session.openBucket(index)
            solveCurrentWord(session)
            session.closeWord()
        }

        XCTAssertEqual(session.buckets.map(\.status), [.done, .done, .done])
        XCTAssertTrue(session.isLevelComplete)
        XCTAssertEqual(completedLevels, [1])
    }

    func testReopeningADoneBucketShowsTheSolvedWord() {
        let session = makeSession()
        session.openBucket(1)
        solveCurrentWord(session)
        session.closeWord()

        session.openBucket(1)

        let word = session.word
        XCTAssertEqual(word?.spec.word, "DOG")
        XCTAssertEqual(word?.isComplete, true)
        XCTAssertEqual(word?.placed.count, word?.spec.gaps.count)
        XCTAssertEqual(word?.remaining, [])
        XCTAssertEqual(session.buckets[1].status, .done)
    }

    func testReopeningADoneWordAtLaterLevelsLeavesNoDecoysInTheTray() {
        let session = makeSession(level: 31, words: ["PLANET", "GARDEN", "SILVER"])
        var attempts: [Bool] = []
        session.onAttempt = { _, _, correct in attempts.append(correct) }

        session.openBucket(0)
        XCTAssertFalse(
            session.word?.spec.decoys.isEmpty ?? true,
            "Level 31+ words carry a decoy"
        )
        solveCurrentWord(session)
        XCTAssertEqual(session.buckets[0].status, .done)

        session.closeWord()
        session.openBucket(0)

        XCTAssertEqual(session.word?.remaining, [])
        XCTAssertEqual(session.word?.placed.count, session.word?.spec.gaps.count)
        XCTAssertEqual(session.word?.isComplete, true)

        // A stray tap on the review card must not record a mistake against a
        // word that was already solved first try.
        XCTAssertEqual(session.place(tileID: "t0", slot: session.word!.spec.gaps[0]), .wrong)
        XCTAssertEqual(session.mistakeCount(forWord: 0), 0)
        XCTAssertFalse(attempts.contains(false))
    }

    /// A level restored with every word done is already complete. Reopening a
    /// finished level from the map must offer “Play again”; it must not wait for
    /// a word to be solved again in this visit.
    func testDoneWordsAllThreeRestoreLevelCompletion() {
        let session = LevelSession(
            level: 1,
            language: .en,
            content: makeContent(level: 1, words: ["CAT", "DOG", "SUN"]),
            doneWords: [0, 1, 2]
        )

        XCTAssertEqual(session.buckets.map(\.status), [.done, .done, .done])
        XCTAssertTrue(session.isLevelComplete)
    }

    func testDoneWordsFewerThanThreeDoNotCompleteTheLevel() {
        let session = LevelSession(
            level: 1,
            language: .en,
            content: makeContent(level: 1, words: ["CAT", "DOG", "SUN"]),
            doneWords: [0, 1]
        )

        XCTAssertEqual(session.buckets.map(\.status), [.done, .done, .closed])
        XCTAssertFalse(session.isLevelComplete)
    }

    func testDoneBucketsRestoredFromProgressAreNotRenotified() {
        var progress = WorldProgress()
        progress.levelWords = [1: [0, 1]]

        let session = LevelSession(
            level: 1,
            language: .en,
            content: makeContent(level: 1, words: ["CAT", "DOG", "SUN"]),
            progress: progress
        )
        var completions = 0
        session.onWordComplete = { _, _, _ in completions += 1 }

        XCTAssertEqual(session.buckets.map(\.status), [.done, .done, .closed])
        XCTAssertEqual(session.buckets[0].word, "CAT")

        session.openBucket(0)
        XCTAssertEqual(session.word?.isComplete, true)
        solveCurrentWord(session)
        XCTAssertEqual(completions, 0)
    }

    // MARK: - Mistakes

    func testWrongPlacementIncrementsTheWordMistakeCount() throws {
        let session = makeSession(level: 5, words: ["PLANET", "GARDEN", "SILVER"])
        var attempts: [Bool] = []
        session.onAttempt = { _, _, correct in attempts.append(correct) }

        session.openBucket(0)
        let move = try XCTUnwrap(wrongMove(in: session))
        _ = session.place(tileID: move.tileID, slot: move.slot)

        XCTAssertEqual(session.mistakeCount(forWord: 0), 1)
        XCTAssertEqual(session.wordMistakes, [0: 1])
        XCTAssertEqual(attempts, [false])
    }

    func testMistakeSurvivesClosingAndReopeningThePanel() {
        let session = makeSession(level: 5, words: ["PLANET", "GARDEN", "SILVER"])
        var completions: [Bool] = []
        session.onWordComplete = { _, _, firstTry in completions.append(firstTry) }

        session.openBucket(0)
        let move = try? XCTUnwrap(wrongMove(in: session))
        if let move { _ = session.place(tileID: move.tileID, slot: move.slot) }
        session.closeWord()

        session.openBucket(0)
        XCTAssertEqual(session.mistakeCount(forWord: 0), 1)
        solveCurrentWord(session)

        XCTAssertEqual(completions, [false])
    }

    func testMistakeSurvivesBackgroundingAndForegrounding() {
        let session = makeSession(level: 5, words: ["PLANET", "GARDEN", "SILVER"])
        var completions: [Bool] = []
        session.onWordComplete = { _, _, firstTry in completions.append(firstTry) }

        session.openBucket(0)
        let move = try? XCTUnwrap(wrongMove(in: session))
        if let move { _ = session.place(tileID: move.tileID, slot: move.slot) }

        session.pauseHints()
        session.resumeHints()

        XCTAssertEqual(session.mistakeCount(forWord: 0), 1)
        session.closeWord()
        session.openBucket(0)
        XCTAssertEqual(session.mistakeCount(forWord: 0), 1)
        solveCurrentWord(session)

        XCTAssertEqual(completions, [false])
    }

    func testSavedMistakesAndHintsAreRestoredOnReentry() {
        var progress = WorldProgress()
        progress.wordMistakes = ["5:0": 2, "5:1": 1, "4:2": 5]
        progress.hintedLevels = [5]
        var completions: [Bool] = []

        let session = makeSession(
            level: 5,
            words: ["PLANET", "GARDEN", "SILVER"],
            progress: progress
        )
        session.onWordComplete = { _, _, firstTry in completions.append(firstTry) }

        XCTAssertTrue(session.hintedThisLevel)
        XCTAssertEqual(session.mistakeCount(forWord: 0), 2)
        XCTAssertEqual(session.mistakeCount(forWord: 1), 1)
        XCTAssertEqual(session.mistakeCount(forWord: 2), 0)
        XCTAssertEqual(session.wordMistakes, [0: 2, 1: 1])

        session.openBucket(0)
        solveCurrentWord(session)
        XCTAssertEqual(completions, [false])
    }

    // MARK: - Hints

    func testManualHintMarksTheLevelForTheRestOfTheLevel() {
        let session = makeSession()
        var hints = 0
        session.onHintUsed = { _ in hints += 1 }

        session.openBucket(0)
        XCTAssertNotNil(session.requestHint())
        XCTAssertTrue(session.hintedThisLevel)
        XCTAssertEqual(hints, 1)

        session.closeWord()
        session.openBucket(1)
        XCTAssertTrue(session.hintedThisLevel)
        XCTAssertEqual(hints, 1)
    }

    func testRequestHintWithoutAnOpenWordIsIgnored() {
        let session = makeSession()
        var hints = 0
        session.onHintUsed = { _ in hints += 1 }

        XCTAssertNil(session.requestHint())
        XCTAssertFalse(session.hintedThisLevel)
        XCTAssertEqual(hints, 0)
    }

    func testAnExhaustedHintBudgetVetoesThePressAndTheSpend() {
        let session = makeSession()
        var remaining = 1
        var spends = 0
        session.canRequestHint = { remaining > 0 }
        session.onHintUsed = { _ in
            spends += 1
            remaining -= 1
        }

        session.openBucket(0)
        XCTAssertTrue(isPulseSlot(session.requestHint()))
        XCTAssertEqual(spends, 1)
        XCTAssertEqual(remaining, 0)
        XCTAssertTrue(session.hintedThisLevel)

        let step = session.hintStep
        let hint = session.lastHint

        // The gate runs before evidence, callbacks and the chain, so an
        // exhausted reserve grants nothing.
        XCTAssertNil(session.requestHint())
        XCTAssertEqual(spends, 1)
        XCTAssertEqual(session.hintStep, step)
        XCTAssertEqual(session.lastHint, hint)
    }

    func testManualHintsWalkTheChainAndRestartAfterAnAutoPlace() {
        let session = makeSession(level: 5, words: ["PLANET", "GARDEN", "SILVER"])
        var hints = 0
        session.onHintUsed = { _ in hints += 1 }

        session.openBucket(0)
        XCTAssertTrue(isPulseSlot(session.requestHint()))
        XCTAssertEqual(session.hintStep, 1)
        XCTAssertTrue(isPulseTile(session.requestHint()))
        XCTAssertEqual(session.hintStep, 2)
        XCTAssertTrue(isAutoPlace(session.requestHint()))
        XCTAssertEqual(session.hintStep, 3)
        XCTAssertEqual(session.word?.placed.count, 1)

        // A deliberate press is an interaction: it restarts the chain.
        XCTAssertTrue(isPulseSlot(session.requestHint()))
        XCTAssertEqual(session.hintStep, 1)
        XCTAssertEqual(session.word?.placed.count, 1)
        XCTAssertEqual(hints, 4)
    }

    func testManualHintIsReportedBeforeTheWordItCompletes() {
        let session = makeSession()
        var events: [String] = []
        session.onHintUsed = { _ in events.append("hint") }
        session.onWordComplete = { _, _, _ in events.append("word") }

        session.openBucket(0)
        _ = session.requestHint()
        _ = session.requestHint()
        _ = session.requestHint()

        XCTAssertEqual(events, ["hint", "hint", "hint", "word"])
        XCTAssertEqual(session.buckets[0].status, .done)
    }

    func testAutoHintChainPulsesSlotThenTileThenPlacesOnce() async {
        let session = makeSession(level: 5, words: ["PLANET", "GARDEN", "SILVER"])
        var manualHints = 0
        session.onHintUsed = { _ in manualHints += 1 }

        session.openBucket(0)
        XCTAssertEqual(session.hintStep, 0)

        let pulsedSlot = await waitUntil { self.isPulseSlot(session.lastHint) }
        XCTAssertTrue(pulsedSlot)
        XCTAssertEqual(session.hintStep, 1)

        let pulsedTile = await waitUntil { self.isPulseTile(session.lastHint) }
        XCTAssertTrue(pulsedTile)
        XCTAssertEqual(session.hintStep, 2)

        let placed = await waitUntil { self.isAutoPlace(session.lastHint) }
        XCTAssertTrue(placed)
        XCTAssertEqual(session.hintStep, 3)
        XCTAssertEqual(session.word?.placed.count, 1)

        // The chain stops until the child touches something.
        try? await Task.sleep(nanoseconds: 200_000_000)
        XCTAssertEqual(session.word?.placed.count, 1)
        XCTAssertEqual(manualHints, 0)
    }

    func testPausedHintsDoNotFireUntilResumed() async {
        let session = makeSession()
        session.openBucket(0)
        session.pauseHints()

        try? await Task.sleep(nanoseconds: 200_000_000)
        XCTAssertNil(session.lastHint)
        XCTAssertEqual(session.hintStep, 0)

        session.resumeHints()
        let pulsedSlot = await waitUntil { self.isPulseSlot(session.lastHint) }
        XCTAssertTrue(pulsedSlot)
    }

    // MARK: - Reset

    func testResetClearsTheLevelEvidenceButNotTheWorldProgress() {
        var progress = WorldProgress()
        progress.levelWords = [5: [0]]
        let originalProgress = progress

        let session = makeSession(
            level: 5,
            words: ["PLANET", "GARDEN", "SILVER"],
            progress: progress
        )
        var completions = 0
        session.onWordComplete = { _, _, _ in completions += 1 }

        session.openBucket(1)
        let move = try? XCTUnwrap(wrongMove(in: session))
        if let move { _ = session.place(tileID: move.tileID, slot: move.slot) }
        _ = session.requestHint()
        session.closeWord()

        session.reset()

        XCTAssertEqual(session.buckets.map(\.status), [.closed, .closed, .closed])
        XCTAssertNil(session.openIndex)
        XCTAssertNil(session.word)
        XCTAssertFalse(session.isLevelComplete)
        XCTAssertFalse(session.hintedThisLevel)
        XCTAssertEqual(session.wordMistakes, [:])
        XCTAssertEqual(progress, originalProgress)

        session.openBucket(1)
        XCTAssertEqual(session.mistakeCount(forWord: 1), 0)
        XCTAssertFalse(session.hintedThisLevel)
        solveCurrentWord(session)
        XCTAssertEqual(completions, 1)
    }
}
