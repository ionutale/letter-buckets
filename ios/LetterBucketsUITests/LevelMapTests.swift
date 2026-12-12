import XCTest

/// The level map and the level screen it opens.
///
/// `--ui-test` gives a deterministic English save with level 1 open, so chapter
/// 1 holds the only playable level and every later level is locked. The test
/// walks the map, proves a locked tap only shows the toast, and then opens level
/// 1 to assert the level screen's plate, theme, buckets and done count.
final class LevelMapTests: XCTestCase {
    override func setUpWithError() throws {
        continueAfterFailure = false
    }

    private func launchMap() -> XCUIApplication {
        let app = XCUIApplication()
        app.launchArguments = ["--ui-test"]
        app.launch()

        let play = app.buttons["home.play"]
        XCTAssertTrue(play.waitForExistence(timeout: 10), "The Play button is missing.")
        play.tap()

        XCTAssertTrue(
            app.staticTexts["Levels"].waitForExistence(timeout: 5),
            "Play must open the level map."
        )
        return app
    }

    func testMapShowsChapterTabsAndLevelsThenLockedTapAndLevelScreen() {
        let app = launchMap()

        // Five chapter tabs, each a real control.
        for chapter in 1...ProgressRulesForUITests.chapterCount {
            XCTAssertTrue(
                app.buttons["map.chapter.\(chapter)"].exists,
                "Chapter tab \(chapter) is missing."
            )
        }
        XCTAssertTrue(app.buttons["map.back"].exists, "The map has no back action.")
        XCTAssertTrue(
            app.buttons["map.chapter.1"].isSelected,
            "The chapter that holds the current level must be selected by default."
        )

        // The first chapter owns levels 1–10 and nothing after it.
        for level in 1...10 {
            XCTAssertTrue(
                app.buttons["map.level.\(level)"].exists,
                "Chapter 1 must show level \(level)."
            )
        }
        XCTAssertFalse(app.buttons["map.level.11"].exists, "Chapter 1 must not show level 11.")

        // State is spoken, not only coloured: current, then locked.
        XCTAssertEqual(
            app.buttons["map.level.1"].value as? String,
            "Current",
            "A clean save leaves level 1 as the current level."
        )
        XCTAssertEqual(
            app.buttons["map.level.2"].value as? String,
            "Locked",
            "Level 2 is locked until level 1 is finished."
        )

        // Chapter 2 swaps the ten-level grid.
        app.buttons["map.chapter.2"].tap()
        XCTAssertTrue(
            app.buttons["map.level.11"].waitForExistence(timeout: 3),
            "Chapter 2 must show level 11."
        )
        XCTAssertTrue(app.buttons["map.level.20"].exists, "Chapter 2 must show level 20.")
        XCTAssertFalse(app.buttons["map.level.1"].exists, "Chapter 2 must not show level 1.")
        XCTAssertFalse(app.buttons["map.level.21"].exists, "Chapter 2 must not show level 21.")
        XCTAssertTrue(
            app.buttons["map.chapter.2"].isSelected,
            "The tapped chapter must become the selected tab."
        )

        // A locked tap explains itself and never navigates.
        app.buttons["map.level.12"].tap()
        let toast = app.staticTexts["map.toast"]
        XCTAssertTrue(
            toast.waitForExistence(timeout: 3),
            "A locked level must show the finish-level-first toast."
        )
        XCTAssertEqual(toast.label, "Finish level 1 first.")
        XCTAssertTrue(app.buttons["map.back"].exists, "A locked tap must stay on the map.")
        XCTAssertFalse(app.buttons["level.back"].exists, "A locked tap must not open a level.")

        // Back to chapter 1, then open the only playable level.
        app.buttons["map.chapter.1"].tap()
        let firstLevel = app.buttons["map.level.1"]
        XCTAssertTrue(firstLevel.waitForExistence(timeout: 3))
        firstLevel.tap()

        XCTAssertTrue(
            app.buttons["level.back"].waitForExistence(timeout: 5),
            "Level 1 must open the level screen."
        )
        XCTAssertTrue(
            app.staticTexts["level.theme"].exists,
            "The level screen must show its theme."
        )
        XCTAssertEqual(
            app.staticTexts["level.theme"].label,
            "Pets",
            "Level 1 of world 1 is the Pets level."
        )
        XCTAssertEqual(
            app.staticTexts["level.doneCount"].label,
            "0 of 3 words done",
            "A fresh level starts with no words done."
        )
        XCTAssertTrue(app.buttons["level.mute"].exists, "The level screen has no mute control.")

        let plate = app.descendants(matching: .any)["level.plate"].firstMatch
        XCTAssertTrue(
            plate.waitForExistence(timeout: 3),
            "The level plate is missing."
        )

        for index in 0..<3 {
            XCTAssertTrue(
                app.buttons["level.bucket.\(index)"].exists,
                "Bucket \(index) is missing."
            )
        }

        XCTAssertFalse(
            app.buttons["level.playAgain"].exists,
            "Play again only appears when all three buckets are done."
        )
    }

    /// A finished level reopened from its done tile is complete on entry. The
    /// level screen must show “Play again” without waiting for a word to be
    /// solved, and the action must reset the level.
    func testReopenedFinishedLevelOffersPlayAgain() {
        let app = XCUIApplication()
        app.launchArguments = ["--ui-test", "--ui-test-finished-level"]
        app.launch()

        XCTAssertTrue(
            app.buttons["level.back"].waitForExistence(timeout: 10),
            "The finished-level fixture must open its level."
        )
        XCTAssertEqual(
            app.staticTexts["level.doneCount"].label,
            "3 of 3 words done",
            "All three restored words are done."
        )
        for index in 0..<3 {
            XCTAssertEqual(
                app.buttons["level.bucket.\(index)"].value as? String,
                "Done",
                "Restored bucket \(index) must be done."
            )
        }

        let playAgain = app.buttons["level.playAgain"]
        XCTAssertTrue(
            playAgain.waitForExistence(timeout: 3),
            "A reopened finished level must offer Play again."
        )

        playAgain.tap()

        XCTAssertEqual(
            waitUntilGone(playAgain),
            .completed,
            "Play again must reset the level and hide itself."
        )
        XCTAssertEqual(app.staticTexts["level.doneCount"].label, "0 of 3 words done")
        XCTAssertEqual(app.buttons["level.bucket.0"].value as? String, "Closed")
    }

    /// The map opens on the chapter that holds the current level. Chapter 5 is
    /// off the right edge of a phone-width tab row, so the tab must scroll into
    /// view (and stay tappable) when the map appears on a later chapter.
    func testMapScrollsTheSelectedChapterIntoView() {
        let app = XCUIApplication()
        app.launchArguments = ["--ui-test", "--ui-test-later-chapter"]
        app.launch()

        let chapterFive = app.buttons["map.chapter.5"]
        XCTAssertTrue(
            chapterFive.waitForExistence(timeout: 10),
            "The later-chapter fixture must open the level map."
        )
        XCTAssertEqual(
            waitUntilHittable(chapterFive),
            .completed,
            "The selected chapter tab must be on screen when the map opens."
        )
        XCTAssertTrue(
            chapterFive.isSelected,
            "Chapter 5 holds the current level and must be the selected tab."
        )
        XCTAssertTrue(
            app.buttons["map.level.41"].exists,
            "Chapter 5 must show the current level."
        )
        XCTAssertEqual(app.buttons["map.level.41"].value as? String, "Current")
    }

    // MARK: - Helpers

    private func waitUntilHittable(
        _ element: XCUIElement,
        timeout: TimeInterval = 3
    ) -> XCTWaiter.Result {
        let expectation = XCTNSPredicateExpectation(
            predicate: NSPredicate(format: "isHittable == true"),
            object: element
        )
        return XCTWaiter().wait(for: [expectation], timeout: timeout)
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

/// The app target and the UI-test target do not share code, so the grid size is
/// repeated here rather than imported.
private enum ProgressRulesForUITests {
    static let chapterCount = 5
}
