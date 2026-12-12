import XCTest

/// The level-complete overlay: appear after the third word, the three words
/// with their speakers, the sticker, the chapter stamp, the newly earned badges
/// and the next action.
///
/// `--ui-test` supplies an isolated English save. `--ui-test-fast-hints`
/// shortens the idle hint chain to 0.25 s, so every word in these tests is
/// solved by the automatic chain: one light interaction restarts the chain and
/// one correct letter lands. That path records no wrong placement and spends no
/// manual hint, which is exactly what the first-try and no-help badges need.
///
/// `--ui-test-chapter-ten` seeds levels 1–9 as clean, hint-free finishes and
/// opens level 10, so the chapter stamp can be asserted without clearing nine
/// levels by hand. `--ui-test-finished-level` reopens a level whose three words
/// are already done: the overlay must not appear for a restored completion.
final class CompletionTests: XCTestCase {
    override func setUpWithError() throws {
        continueAfterFailure = false
    }

    // MARK: - The overlay and Next

    func testCompletingLevelOneShowsTheOverlayWordsStickerAndNext() {
        let app = launch(["--ui-test-fast-hints"])
        openLevelOne(app)
        dismissCoach(app)

        completeLevel(app, gapsPerWord: 1)

        let complete = element(app, "complete")
        XCTAssertTrue(
            complete.waitForExistence(timeout: 6),
            "The third word must open the level-complete overlay after the panel closes."
        )
        // The card is modal: the covered level must not be reachable with
        // VoiceOver/Switch Control while it is up. XCUITest still lists
        // accessibility-hidden SwiftUI nodes, so this asserts the hit-testing
        // guard as well as the visible card.
        XCTAssertFalse(
            app.buttons["level.back"].isHittable,
            "The covered level's back control must not be hittable."
        )
        XCTAssertFalse(
            app.buttons["level.bucket.0"].isHittable,
            "The covered level's buckets must not be hittable."
        )
        XCTAssertFalse(
            app.buttons["level.playAgain"].isHittable,
            "The covered level's Play again must not be hittable."
        )
        XCTAssertTrue(app.buttons["complete.next"].exists, "The overlay needs a primary action.")
        XCTAssertTrue(app.buttons["complete.back"].exists, "The overlay needs a back action.")
        XCTAssertTrue(
            element(app, "complete.sticker").exists,
            "A finished level shows its new sticker."
        )
        XCTAssertTrue(
            element(app, "complete.words").exists,
            "The overlay groups the three solved words."
        )

        let words = (0..<3).map { app.buttons["complete.word.\($0)"] }
        XCTAssertTrue(words.allSatisfy(\.exists), "Each solved word needs a card.")
        XCTAssertEqual(
            words.map(\.label),
            ["CAT", "DOG", "MOUSE"],
            "The overlay shows the level's three words in order, each with a speaker."
        )

        XCTAssertFalse(
            element(app, "complete.stamp").exists,
            "Only a chapter's tenth level shows a stamp."
        )

        app.buttons["complete.next"].tap()

        XCTAssertTrue(
            app.buttons["level.back"].waitForExistence(timeout: 5),
            "Next must open the next level in the world."
        )
        XCTAssertEqual(
            app.staticTexts["level.theme"].label,
            "Breakfast",
            "Level 1's next level is level 2."
        )
        XCTAssertEqual(app.staticTexts["level.doneCount"].label, "0 of 3 words done")
        XCTAssertFalse(element(app, "complete").exists, "The old overlay must be gone.")
    }

    // MARK: - Chapter stamp and new badges

    func testCompletingLevelTenShowsTheChapterStampAndFirstTryBadge() {
        let app = launch(["--ui-test-chapter-ten", "--ui-test-fast-hints"])

        XCTAssertTrue(
            app.buttons["level.back"].waitForExistence(timeout: 10),
            "The chapter-ten fixture must open level 10."
        )
        XCTAssertEqual(app.staticTexts["level.theme"].label, "Bedtime")

        completeLevel(app, gapsPerWord: 4)

        XCTAssertTrue(
            element(app, "complete").waitForExistence(timeout: 6),
            "Finishing level 10 must open the level-complete overlay."
        )

        let stamp = element(app, "complete.stamp")
        XCTAssertTrue(stamp.exists, "Level 10 completes chapter 1 and shows its stamp.")
        XCTAssertTrue(
            stamp.label.contains("Chapter 1"),
            "The stamp names the finished chapter."
        )

        XCTAssertTrue(
            element(app, "complete.badges").exists,
            "The clean, hint-free run earns chapter badges."
        )
        XCTAssertTrue(
            app.staticTexts["All first try"].waitForExistence(timeout: 3),
            "All three clean words must show the new first-try badge."
        )
    }

    // MARK: - Restored completion

    /// R38: only a fresh third-word completion opens the overlay. A level
    /// reopened with its three saved words done offers Play again instead.
    func testAReopenedFinishedLevelDoesNotShowTheOverlay() {
        let app = launch(["--ui-test-finished-level"])

        XCTAssertTrue(
            app.buttons["level.back"].waitForExistence(timeout: 10),
            "The finished-level fixture must open its level."
        )
        XCTAssertTrue(
            app.buttons["level.playAgain"].waitForExistence(timeout: 3),
            "A restored finished level offers Play again."
        )
        XCTAssertFalse(
            element(app, "complete").exists,
            "A restored completion must never present the overlay."
        )
    }

    // MARK: - Solving a level

    /// Opens each bucket, lets the automatic hint chain place every gap and
    /// closes the done card. The third close reveals the overlay.
    private func completeLevel(_ app: XCUIApplication, gapsPerWord: Int) {
        for index in 0..<3 {
            openBucket(app, index)
            solveCurrentWord(app, gaps: gapsPerWord)

            let back = app.buttons["wordPanel.backToBuckets"]
            XCTAssertTrue(
                back.waitForExistence(timeout: 5),
                "Word \(index + 1) must finish and show the done card."
            )
            back.tap()
            XCTAssertEqual(
                waitUntilGone(app.buttons["wordPanel.close"]),
                .completed,
                "The done card must close the word panel."
            )
        }
    }

    /// The idle chain places one letter per interaction. Tapping an empty slot
    /// with no tile selected is a harmless interaction: it restarts the chain
    /// without spending a manual hint or recording a mistake.
    private func solveCurrentWord(_ app: XCUIApplication, gaps: Int) {
        let done = element(app, "wordPanel.done")
        var placed = placedSlotCount(app)

        for _ in 0..<(gaps + 3) {
            if done.exists { return }
            if let empty = emptySlotIndex(app) {
                app.buttons["wordPanel.slot.\(empty)"].tap()
            }

            let deadline = Date().addingTimeInterval(4)
            while Date() < deadline {
                if done.exists { return }
                if placedSlotCount(app) > placed { break }
                Thread.sleep(forTimeInterval: 0.1)
            }
            placed = placedSlotCount(app)
        }

        _ = done.waitForExistence(timeout: 5)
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

    private func openBucket(_ app: XCUIApplication, _ index: Int) {
        let bucket = app.buttons["level.bucket.\(index)"]
        XCTAssertTrue(
            bucket.waitForExistence(timeout: 5),
            "Bucket \(index + 1) is missing."
        )
        bucket.tap()
        XCTAssertTrue(
            app.buttons["wordPanel.close"].waitForExistence(timeout: 5),
            "Tapping bucket \(index + 1) must open the word panel."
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

    private func emptySlotIndex(_ app: XCUIApplication) -> Int? {
        (0..<8).first {
            let slot = app.buttons["wordPanel.slot.\($0)"]
            return slot.exists && slot.label.hasPrefix("Empty slot")
        }
    }

    private func placedSlotCount(_ app: XCUIApplication) -> Int {
        (0..<8).filter {
            let slot = app.buttons["wordPanel.slot.\($0)"]
            return slot.exists && !slot.label.hasPrefix("Empty slot")
        }.count
    }

    private func waitUntilGone(
        _ element: XCUIElement,
        timeout: TimeInterval = 5
    ) -> XCTWaiter.Result {
        let expectation = XCTNSPredicateExpectation(
            predicate: NSPredicate(format: "exists == false"),
            object: element
        )
        return XCTWaiter().wait(for: [expectation], timeout: timeout)
    }
}
