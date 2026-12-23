import XCTest

/// Drives the App Store app preview recording: the screenshot save (levels
/// 1–9 done, level 10 ready) opens on Home, plays level 10's three words by
/// dragging every tray tile into its gap, shows the level-complete card and
/// returns to the map.
///
/// `capture-app-preview.sh` records the simulator screen while this test runs.
/// The holds below are paced for a 15–30 second preview: the test settles on
/// each screen, lets the drag ghost read on screen and gives the completion
/// card time to land.
final class AppPreviewTests: XCTestCase {
    private struct PreviewWord {
        let word: String
        let gaps: [Int]
    }

    private static let englishWords = [
        PreviewWord(word: "BLANKET", gaps: [0, 2, 3, 5]),
        PreviewWord(word: "PILLOW", gaps: [0, 1, 3, 4]),
        PreviewWord(word: "PYJAMAS", gaps: [0, 2, 3, 5])
    ]

    private static let italianWords = [
        PreviewWord(word: "CUSCINO", gaps: [2, 3, 4, 5]),
        PreviewWord(word: "COPERTA", gaps: [1, 2, 3, 6]),
        PreviewWord(word: "STELLA", gaps: [0, 1, 3, 4])
    ]

    override func setUpWithError() throws {
        continueAfterFailure = false
    }

    func testEnglishAppPreview() throws {
        try recordPreview(code: "en", words: Self.englishWords)
    }

    func testItalianAppPreview() throws {
        try recordPreview(code: "it", words: Self.italianWords)
    }

    // MARK: - Playthrough

    private func recordPreview(code: String, words: [PreviewWord]) throws {
        let app = XCUIApplication()
        app.launchArguments = [
            "--ui-test",
            "--ui-test-no-hints",
            "--ui-test-hide-system-ui",
            "--ui-test-language=\(code)",
            "--ui-test-screenshot"
        ]
        app.launch()

        let play = app.buttons["home.play"]
        XCTAssertTrue(play.waitForExistence(timeout: 20), "The home did not appear.")
        mark("home_visible")
        settle(1.5)
        mark("play_tap")
        play.tap()

        let levelTen = app.buttons["map.level.10"]
        XCTAssertTrue(levelTen.waitForExistence(timeout: 10), "The level map did not open.")
        mark("map_visible")
        settle(1.4)
        mark("level10_tap")
        levelTen.tap()

        let firstBucket = app.buttons["level.bucket.0"]
        XCTAssertTrue(firstBucket.waitForExistence(timeout: 10), "Level 10 did not open.")
        mark("level_visible")
        settle(1.2)

        for index in 0..<words.count {
            let bucket = app.buttons["level.bucket.\(index)"]
            XCTAssertTrue(bucket.waitForExistence(timeout: 5), "Bucket \(index) is missing.")
            mark("bucket_tap_\(index)")
            bucket.tap()

            let close = app.buttons["wordPanel.close"]
            XCTAssertTrue(close.waitForExistence(timeout: 8), "Word \(index) did not open.")
            mark("panel_open_\(index)")
            settle(0.65)
            solve(word: words[index], app: app)
            mark("word_complete_\(index)")

            let done = app.descendants(matching: .any).matching(identifier: "wordPanel.done").firstMatch
            XCTAssertTrue(done.waitForExistence(timeout: 5), "Word \(index) did not complete.")
            settle(1.1)

            let back = app.buttons["wordPanel.backToBuckets"]
            XCTAssertTrue(back.waitForExistence(timeout: 3), "Back to buckets is missing.")
            mark("back_to_buckets_\(index)")
            back.tap()
            XCTAssertEqual(
                waitUntilGone(close),
                .completed,
                "The done card must close the word panel."
            )
            settle(index == words.count - 1 ? 0.35 : 0.55)
        }

        let complete = app.descendants(matching: .any).matching(identifier: "complete").firstMatch
        XCTAssertTrue(complete.waitForExistence(timeout: 6), "The completion card did not appear.")
        mark("complete_visible")
        settle(3.6)

        let backToLevels = app.buttons["complete.back"]
        XCTAssertTrue(backToLevels.exists, "The completion card needs its back action.")
        mark("back_to_levels_tap")
        backToLevels.tap()
        XCTAssertTrue(
            app.buttons["map.back"].waitForExistence(timeout: 6),
            "Back to levels must open the map."
        )
        mark("map_after_visible")
        settle(2.2)
        mark("end")
    }

    // MARK: - Word solving

    /// Drags each gap's own tile from the tray to its slot. `t0…t3` are
    /// assigned in ascending gap order by `PuzzleEngine`, so tile `tN` belongs
    /// to `gaps[N]` regardless of the shuffled tray order.
    private func solve(word: PreviewWord, app: XCUIApplication) {
        for (tileIndex, slotIndex) in word.gaps.enumerated() {
            let tile = app.descendants(matching: .any)
                .matching(identifier: "wordPanel.tile.t\(tileIndex)")
                .firstMatch
            let slot = app.buttons["wordPanel.slot.\(slotIndex)"]
            XCTAssertTrue(tile.waitForExistence(timeout: 5), "Missing tile t\(tileIndex) for \(word.word).")
            XCTAssertTrue(slot.waitForExistence(timeout: 5), "Missing slot \(slotIndex) for \(word.word).")
            tile.press(forDuration: 0.12, thenDragTo: slot)
            settle(0.22)
        }
    }

    // MARK: - Helpers

    private func settle(_ seconds: TimeInterval) {
        Thread.sleep(forTimeInterval: seconds)
    }

    private func mark(_ name: String) {
        print("LETTERBUCKETS_PREVIEW_EVENT \(name) \(Date().timeIntervalSince1970)")
    }

    private func waitUntilGone(
        _ element: XCUIElement,
        timeout: TimeInterval = 4
    ) -> XCTWaiter.Result {
        let expectation = XCTNSPredicateExpectation(
            predicate: NSPredicate(format: "exists == false"),
            object: element
        )
        return XCTWaiter().wait(for: [expectation], timeout: timeout)
    }
}
