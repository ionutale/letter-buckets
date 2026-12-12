import XCTest

/// The word panel: clue, word row, tray, hints and both input paths.
///
/// Every fixture uses `--ui-test`: an isolated English save, a cleared pack
/// root and a client that never reaches the network. The shared save resets on
/// launch, so each test starts from level 1.
///
/// - `.clean` opens level 1 with the coach mark still pending.
/// - `--ui-test-hard-hints` selects Hard mode (5 manual hints in the chapter)
///   so a spent hint is visible as 5 → 4 on the button.
/// - `--ui-test-two-gaps` clears levels 1–4 and opens level 5, whose words have
///   two gaps: one tile can fill a gap while the other proves a wrong drop.
/// - `--ui-test-fast-hints` shortens the idle chain to 0.25 s so the automatic
///   slot → tile → auto-place steps finish inside a test.
final class WordPanelTests: XCTestCase {
    override func setUpWithError() throws {
        continueAfterFailure = false
    }

    // MARK: - Panel contents and coach marks

    func testPanelShowsTheClueWordRowTrayHintAndCoachStep() {
        let app = launch()
        openLevelOne(app)

        XCTAssertTrue(
            element(app, "coach").waitForExistence(timeout: 3),
            "Level 1 must show coach step 1 while the coach is pending."
        )
        XCTAssertTrue(element(app, "coach").label.contains("Tap a bucket"))
        XCTAssertTrue(app.buttons["coach.gotIt"].exists)

        // Dismissing the bucket card must not suppress the panel card: the two
        // steps are tracked independently.
        app.buttons["coach.gotIt"].tap()
        XCTAssertEqual(
            waitUntilGone(element(app, "coach")),
            .completed,
            "Got it must dismiss coach step 1."
        )

        openFirstBucket(app)

        XCTAssertTrue(app.buttons["wordPanel.close"].exists, "The panel needs a close action.")
        XCTAssertTrue(app.buttons["wordPanel.hint"].exists, "The panel needs a hint action.")
        XCTAssertTrue(app.buttons["wordPanel.hear"].exists, "The panel needs a hear action.")
        XCTAssertEqual(app.staticTexts["Word 1 of 3"].label, "Word 1 of 3")
        XCTAssertTrue(element(app, "wordPanel.clue").exists, "The clue image is missing.")

        var revealed = 0
        var slots = 0
        for index in 0..<8 {
            if element(app, "wordPanel.word.\(index)").exists { revealed += 1 }
            if app.buttons["wordPanel.slot.\(index)"].exists { slots += 1 }
        }
        XCTAssertGreaterThanOrEqual(revealed, 2, "CAT reveals two letters and hides one.")
        XCTAssertEqual(slots, 1, "Level 1 hides exactly one letter.")
        XCTAssertTrue(
            element(app, "wordPanel.tile.t0").exists,
            "The tray must hold the level's single tile."
        )

        // Step 2 replaces step 1 inside the panel even though step 1 is done.
        XCTAssertTrue(
            element(app, "coach").waitForExistence(timeout: 3),
            "The panel must show coach step 2 after the bucket card is dismissed."
        )
        XCTAssertTrue(
            app.staticTexts["Drag the letter to the gap, or tap it, then tap the gap."].exists,
            "Coach step 2 must explain both input paths."
        )

        app.buttons["coach.gotIt"].tap()
        XCTAssertEqual(
            waitUntilGone(element(app, "coach")),
            .completed,
            "Got it must dismiss the coach mark."
        )

        // Once both steps are done, reopening a word keeps the panel clear.
        app.buttons["wordPanel.close"].tap()
        openFirstBucket(app)
        XCTAssertFalse(
            element(app, "coach").waitForExistence(timeout: 2),
            "A dismissed coach must not return on the next word."
        )
    }

    // MARK: - Tap path

    func testTappingATileThenTheSlotPlacesTheLetter() {
        let app = launch()
        openLevelOne(app)
        openFirstBucket(app)
        dismissCoach(app)

        let tile = element(app, "wordPanel.tile.t0")
        XCTAssertTrue(tile.exists, "The tray tile is missing.")
        let letterLabel = tile.label
        XCTAssertTrue(letterLabel.hasPrefix("Letter "), "A tile must speak its letter.")

        tile.tap()

        guard let slotIndex = emptySlotIndex(app) else {
            return XCTFail("The word row has no empty slot.")
        }
        let slot = app.buttons["wordPanel.slot.\(slotIndex)"]
        XCTAssertTrue(slot.label.hasPrefix("Empty slot"), "The slot must start empty.")

        slot.tap()

        XCTAssertEqual(
            slot.label,
            letterLabel,
            "The letter must land in the tapped slot."
        )
        XCTAssertEqual(waitUntilGone(tile), .completed, "A placed tile leaves the tray.")

        // One gap: the placement completes the word, shows the done card and
        // leaves the panel open for “Back to buckets”.
        XCTAssertTrue(
            element(app, "wordPanel.done").waitForExistence(timeout: 3),
            "Completing the word must show the done card."
        )
        XCTAssertEqual(app.staticTexts["Word complete!"].label, "Word complete!")
        XCTAssertTrue(app.buttons["wordPanel.close"].exists, "The panel must not auto-close.")
    }

    // MARK: - Drag path

    func testDraggingATileToAWrongSlotReturnsItAndLeavesTheWordUnchanged() {
        let app = launch(["--ui-test-two-gaps"])
        XCTAssertTrue(
            app.buttons["level.back"].waitForExistence(timeout: 10),
            "The two-gap fixture must open level 5."
        )
        XCTAssertEqual(app.staticTexts["level.theme"].label, "Toys")
        openFirstBucket(app)

        guard let firstGap = emptySlotIndex(app) else {
            return XCTFail("Level 5 must have an empty slot.")
        }
        XCTAssertEqual(slotIndices(app).count, 2, "Level 5 words hide two letters.")
        let slot = app.buttons["wordPanel.slot.\(firstGap)"]

        // Fill the first gap with the tile that belongs there. One of the two
        // tiles matches; the other bounces back as a wrong-word suggestion.
        for tileID in ["t0", "t1"] where element(app, "wordPanel.tile.\(tileID)").exists {
            element(app, "wordPanel.tile.\(tileID)").tap()
            slot.tap()
            if !slot.label.hasPrefix("Empty") { break }
        }
        XCTAssertFalse(slot.label.hasPrefix("Empty"), "One tile must fill the first gap.")

        let placedLetter = slot.label
        let before = wordSnapshot(app)
        guard let remainingID = ["t0", "t1"].first(where: {
            element(app, "wordPanel.tile.\($0)").exists
        }) else {
            return XCTFail("One tile must remain in the tray.")
        }
        let remaining = element(app, "wordPanel.tile.\(remainingID)")
        XCTAssertTrue(remaining.exists, "The unplaced tile is missing.")

        // Dropping the remaining tile on the filled slot is a wrong placement:
        // it must return to the tray and leave the board untouched.
        remaining.press(forDuration: 0.2, thenDragTo: slot)

        XCTAssertTrue(
            remaining.waitForExistence(timeout: 3),
            "A wrongly dragged tile must return to the tray."
        )
        XCTAssertEqual(slot.label, placedLetter, "A wrong drop must not change the slot.")
        XCTAssertEqual(
            wordSnapshot(app),
            before,
            "A wrong drop must not change the word."
        )
    }

    // MARK: - Hints

    func testHintPulsesASlotAndManualEvidenceSurvivesReopening() {
        let app = launch(["--ui-test-hard-hints"])
        openLevelOne(app)
        openFirstBucket(app)

        let hint = app.buttons["wordPanel.hint"]
        XCTAssertEqual(
            hint.value as? String,
            "5 hints left",
            "Hard mode starts a chapter with five manual hints."
        )

        hint.tap()

        XCTAssertEqual(
            waitForHintPulse(app),
            .completed,
            "A manual hint must pulse an empty slot first."
        )
        XCTAssertEqual(
            app.buttons["wordPanel.hint"].value as? String,
            "4 hints left",
            "One accepted press spends exactly one hint."
        )

        hint.tap()

        XCTAssertEqual(
            waitForTilePulse(app),
            .completed,
            "The second press must advance to the matching tray tile."
        )
        XCTAssertNil(
            slotPulseIndex(app),
            "The second press must replace the slot ring, not repeat it."
        )
        XCTAssertEqual(
            app.buttons["wordPanel.hint"].value as? String,
            "3 hints left",
            "The second accepted press spends one more hint."
        )

        app.buttons["wordPanel.close"].tap()
        XCTAssertEqual(
            waitUntilGone(app.buttons["wordPanel.close"]),
            .completed,
            "Close must dismiss the panel."
        )

        openFirstBucket(app)

        XCTAssertEqual(
            app.buttons["wordPanel.hint"].value as? String,
            "3 hints left",
            "Manual hint evidence belongs to the level, not the word."
        )
        guard let slotIndex = emptySlotIndex(app) else {
            return XCTFail("Reopening the word must show an empty slot.")
        }
        XCTAssertTrue(
            app.buttons["wordPanel.slot.\(slotIndex)"].label.hasPrefix("Empty slot"),
            "Reopening a word must start it fresh."
        )
    }

    /// The lightbulb walks the same chain the idle timer does. After the slot
    /// and tile pulses, a third press auto-places the letter, which completes
    /// this one-gap word and must show the done card (and cue it once).
    func testAManualHintAutoPlacesAndCompletesTheWord() {
        let app = launch(["--ui-test-hard-hints"])
        openLevelOne(app)
        openFirstBucket(app)

        let hint = app.buttons["wordPanel.hint"]
        hint.tap()
        XCTAssertEqual(waitForHintPulse(app), .completed)
        hint.tap()
        XCTAssertEqual(waitForTilePulse(app), .completed)
        hint.tap()

        XCTAssertTrue(
            element(app, "wordPanel.done").waitForExistence(timeout: 5),
            "The third press must auto-place the last letter and complete the word."
        )
        XCTAssertEqual(
            hint.value as? String,
            "2 hints left",
            "Each manual press spends exactly one hint, auto-place included."
        )
        XCTAssertTrue(app.buttons["wordPanel.close"].exists, "The panel must stay open.")
    }

    // MARK: - Dismissal

    func testSwipingDownClosesThePanel() {
        let app = launch()
        openLevelOne(app)
        openFirstBucket(app)
        dismissCoach(app)

        let start = app.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.32))
        let end = app.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.86))
        start.press(forDuration: 0.1, thenDragTo: end)

        XCTAssertEqual(
            waitUntilGone(app.buttons["wordPanel.close"]),
            .completed,
            "A downward swipe must close the word panel."
        )
        XCTAssertTrue(
            app.buttons["level.back"].waitForExistence(timeout: 3),
            "The panel must reveal the level, not leave the level."
        )
        XCTAssertEqual(
            app.staticTexts["level.doneCount"].label,
            "0 of 3 words done",
            "A swipe close is not a word completion."
        )
    }

    func testTheIdleChainAutoPlacesWithoutSpendingManualHints() {
        let app = launch(["--ui-test-hard-hints", "--ui-test-fast-hints"])
        openLevelOne(app)
        openFirstBucket(app)

        XCTAssertTrue(
            element(app, "wordPanel.done").waitForExistence(timeout: 8),
            "The idle hint chain must pulse a slot, pulse the tile and place it."
        )
        XCTAssertEqual(
            app.buttons["wordPanel.hint"].value as? String,
            "5 hints left",
            "Automatic hints never spend the manual reserve."
        )
    }

    // MARK: - Navigation helpers

    private func launch(_ extraArguments: [String] = []) -> XCUIApplication {
        let app = XCUIApplication()
        app.launchArguments = ["--ui-test"] + extraArguments
        app.launch()
        return app
    }

    private func openLevelOne(_ app: XCUIApplication) {
        let play = app.buttons["home.play"]
        XCTAssertTrue(play.waitForExistence(timeout: 10), "The Play button is missing.")
        play.tap()

        let levelOne = app.buttons["map.level.1"]
        XCTAssertTrue(levelOne.waitForExistence(timeout: 5), "The map must show level 1.")
        levelOne.tap()

        XCTAssertTrue(
            app.buttons["level.back"].waitForExistence(timeout: 5),
            "Level 1 must open."
        )
    }

    private func openFirstBucket(_ app: XCUIApplication) {
        let bucket = app.buttons["level.bucket.0"]
        XCTAssertTrue(bucket.waitForExistence(timeout: 5), "The first bucket is missing.")
        bucket.tap()
        XCTAssertTrue(
            app.buttons["wordPanel.close"].waitForExistence(timeout: 5),
            "Tapping a bucket must open the word panel."
        )
    }

    private func dismissCoach(_ app: XCUIApplication) {
        let gotIt = app.buttons["coach.gotIt"]
        if gotIt.waitForExistence(timeout: 2) {
            gotIt.tap()
            _ = waitUntilGone(gotIt)
        }
    }

    // MARK: - Element helpers

    private func element(_ app: XCUIApplication, _ identifier: String) -> XCUIElement {
        app.descendants(matching: .any).matching(identifier: identifier).firstMatch
    }

    private func slotIndices(_ app: XCUIApplication) -> [Int] {
        (0..<8).filter { app.buttons["wordPanel.slot.\($0)"].exists }
    }

    private func emptySlotIndex(_ app: XCUIApplication) -> Int? {
        slotIndices(app).first {
            app.buttons["wordPanel.slot.\($0)"].label.hasPrefix("Empty slot")
        }
    }

    private func wordSnapshot(_ app: XCUIApplication) -> String {
        var parts: [String] = []
        for index in 0..<8 {
            let slot = app.buttons["wordPanel.slot.\(index)"]
            if slot.exists { parts.append("slot\(index)=\(slot.label)") }
            let letter = element(app, "wordPanel.word.\(index)")
            if letter.exists { parts.append("word\(index)=\(letter.label)") }
        }
        return parts.joined(separator: "|")
    }

    private func slotPulseIndex(_ app: XCUIApplication) -> Int? {
        slotIndices(app).first {
            app.buttons["wordPanel.slot.\($0)"].value as? String == "Hint"
        }
    }

    private func waitForHintPulse(
        _ app: XCUIApplication,
        timeout: TimeInterval = 3
    ) -> XCTWaiter.Result {
        waitForSignal(timeout: timeout) { slotPulseIndex(app) != nil }
    }

    private func waitForTilePulse(
        _ app: XCUIApplication,
        timeout: TimeInterval = 3
    ) -> XCTWaiter.Result {
        waitForSignal(timeout: timeout) {
            ["t0", "t1", "t2", "t3", "t4", "t5"].contains { tileID in
                let tile = element(app, "wordPanel.tile.\(tileID)")
                return tile.exists && tile.value as? String == "Hint"
            }
        }
    }

    private func waitForSignal(
        timeout: TimeInterval,
        _ condition: () -> Bool
    ) -> XCTWaiter.Result {
        let deadline = Date().addingTimeInterval(timeout)
        while Date() < deadline {
            if condition() { return .completed }
            Thread.sleep(forTimeInterval: 0.1)
        }
        return condition() ? .completed : .timedOut
    }

    private func waitUntilGone(
        _ element: XCUIElement,
        timeout: TimeInterval = 3
    ) -> XCTWaiter.Result {
        let expectation = XCTNSPredicateExpectation(
            predicate: NSPredicate(format: "exists == false"),
            object: element
        )
        return XCTWaiter().wait(for: [expectation], timeout: timeout)
    }
}
