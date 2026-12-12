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
}

/// The app target and the UI-test target do not share code, so the grid size is
/// repeated here rather than imported.
private enum ProgressRulesForUITests {
    static let chapterCount = 5
}
