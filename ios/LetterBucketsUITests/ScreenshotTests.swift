import UIKit
import XCTest

/// The App Store screenshot set: five app screens in the five shipped
/// languages at the two required phone sizes.
///
/// The test captures only the app UI, with no device frame, no marketing
/// overlay and no system chrome: the launches pass `--ui-test-hide-system-ui`,
/// which hides the status bar and home indicator for the capture only. The
/// screenshot remains a full-screen native capture, so the PNG is still exactly
/// 1320×2868 or 1242×2688.
///
/// The full-screen PNG must be exactly 1320×2868 (6.9-inch, iPhone 16 Pro Max)
/// or 1242×2688 (6.5-inch, iPhone 11 Pro Max). Any other simulator is skipped
/// so the regular UI suite stays green on an iPhone 16 Pro.
final class ScreenshotTests: XCTestCase {
    private struct StoreSize {
        let folder: String
        let width: Int
        let height: Int
    }

    private static let storeSizes = [
        StoreSize(folder: "6.9-inch", width: 1320, height: 2868),
        StoreSize(folder: "6.5-inch", width: 1242, height: 2688)
    ]

    private static let screens = [
        "home",
        "level-map",
        "word-panel",
        "level-complete",
        "album"
    ]

    private var storeSize: StoreSize!

    override func setUpWithError() throws {
        continueAfterFailure = false
        storeSize = try currentStoreSize()
    }

    func testEnglishScreenshots() throws {
        try captureScreenshotSet(locale: "en-US", code: "en")
    }

    func testItalianScreenshots() throws {
        try captureScreenshotSet(locale: "it", code: "it")
    }

    func testRomanianScreenshots() throws {
        try captureScreenshotSet(locale: "ro", code: "ro")
    }

    func testGermanScreenshots() throws {
        try captureScreenshotSet(locale: "de-DE", code: "de")
    }

    func testRussianScreenshots() throws {
        try captureScreenshotSet(locale: "ru", code: "ru")
    }

    // MARK: - Set

    private func captureScreenshotSet(locale: String, code: String) throws {
        let directory = Self.outputRoot
            .appendingPathComponent(locale, isDirectory: true)
            .appendingPathComponent(storeSize.folder, isDirectory: true)
        try FileManager.default.createDirectory(
            at: directory,
            withIntermediateDirectories: true
        )

        try captureNavigationScreens(code: code, directory: directory)
        try captureCompletionScreen(code: code, directory: directory)
        try captureAlbumScreen(code: code, directory: directory)

        for screen in Self.screens {
            let url = directory.appendingPathComponent("\(screen).png")
            XCTAssertTrue(
                FileManager.default.fileExists(atPath: url.path),
                "Missing App Store screenshot \(locale)/\(storeSize.folder)/\(screen).png."
            )
            guard let image = UIImage(contentsOfFile: url.path), let cgImage = image.cgImage else {
                XCTFail("Could not read \(url.lastPathComponent) for \(locale).")
                continue
            }
            XCTAssertEqual(
                cgImage.width,
                storeSize.width,
                "\(screen).png must be \(storeSize.width) px wide on the \(storeSize.folder) set."
            )
            XCTAssertEqual(
                cgImage.height,
                storeSize.height,
                "\(screen).png must be \(storeSize.height) px tall on the \(storeSize.folder) set."
            )
        }
    }

    private func captureNavigationScreens(code: String, directory: URL) throws {
        let app = launch(code: code, extraArguments: ["--ui-test-screenshot"])

        let play = app.buttons["home.play"]
        XCTAssertTrue(play.waitForExistence(timeout: 20), "The home did not appear.")
        settle()
        try save("home", to: directory)

        play.tap()
        XCTAssertTrue(
            app.buttons["map.back"].waitForExistence(timeout: 10),
            "Play must open the level map."
        )
        let currentLevel = app.buttons["map.level.10"]
        XCTAssertTrue(
            currentLevel.waitForExistence(timeout: 10),
            "The screenshot save must open the map on chapter 1 with level 10 ready."
        )
        // The Play tap reveals the (normally hidden) home indicator briefly.
        settle(3.0)
        try save("level-map", to: directory)

        currentLevel.tap()
        XCTAssertTrue(
            app.buttons["level.back"].waitForExistence(timeout: 10),
            "Level 10 did not open from the map."
        )
        let bucket = app.buttons["level.bucket.0"]
        XCTAssertTrue(bucket.waitForExistence(timeout: 5), "The first bucket is missing.")
        bucket.tap()
        XCTAssertTrue(
            app.buttons["wordPanel.close"].waitForExistence(timeout: 10),
            "Tapping a bucket did not open the word panel."
        )
        // The bucket tap can reveal the (normally hidden) home indicator for a
        // moment; let iOS auto-hide it before the frame.
        settle(3.0)
        try save("word-panel", to: directory)
    }

    private func captureCompletionScreen(code: String, directory: URL) throws {
        let app = launch(
            code: code,
            extraArguments: ["--ui-test-screenshot-complete"]
        )

        XCTAssertTrue(
            app.descendants(matching: .any)["complete"].waitForExistence(timeout: 20),
            "The deterministic completion fixture did not present its card."
        )
        XCTAssertTrue(
            app.buttons["complete.next"].waitForExistence(timeout: 5),
            "The completion card must offer its next action."
        )
        settle()
        try save("level-complete", to: directory)
    }

    /// The last store image must show the same chapter the completion card
    /// celebrated: chapter 1 finished, 10/50 stickers, all four badges earned.
    /// The fixture seeds levels 1–10; the pager opens on chapter 2 (the current
    /// level is 11), so tap chapter 1 before the shot.
    private func captureAlbumScreen(code: String, directory: URL) throws {
        let app = launch(
            code: code,
            extraArguments: ["--ui-test-screenshot-album"]
        )

        let album = app.buttons["home.album"]
        XCTAssertTrue(album.waitForExistence(timeout: 20), "The home album shelf is missing.")
        album.tap()

        let count = app.descendants(matching: .any)["album.count"]
        XCTAssertTrue(count.waitForExistence(timeout: 10), "The album did not open.")
        XCTAssertTrue(
            count.label.contains("10") && count.label.contains("50"),
            "The album screenshot must reflect the completed chapter (10 of 50), got \(count.label)."
        )

        app.buttons["album.dot.1"].tap()
        XCTAssertTrue(
            waitUntilHittable(app.buttons["album.slot.10"]),
            "Chapter 1 must show its finished level-10 sticker."
        )
        XCTAssertTrue(
            app.buttons["album.slot.10"].exists,
            "A finished chapter must fill level 10; an empty slot is not a button."
        )
        for badge in ["star", "firsttry", "nohints", "helpfree"] {
            let earned = app.descendants(matching: .any)["album.badge.1.\(badge).earned"]
            XCTAssertTrue(
                earned.exists,
                "The completed chapter must show its \(badge) badge as earned."
            )
            XCTAssertFalse(
                app.descendants(matching: .any)["album.badge.1.\(badge).missing"].exists,
                "The completed chapter's \(badge) badge must not be in the not-yet state."
            )
        }
        // The pager tap reveals the home indicator for a moment even with
        // `persistentSystemOverlays(.hidden)`. Wait for iOS to auto-hide it so
        // the last frame contains only app UI.
        settle(3.0)
        try save("album", to: directory)
    }

    private func launch(code: String, extraArguments: [String]) -> XCUIApplication {
        let app = XCUIApplication()
        app.launchArguments = [
            "--ui-test",
            "--ui-test-no-hints",
            "--ui-test-hide-system-ui",
            "--ui-test-language=\(code)"
        ] + extraArguments
        app.launch()
        return app
    }

    // MARK: - Capture

    private func save(_ name: String, to directory: URL) throws {
        let screenshot = XCUIScreen.main.screenshot()
        let data = screenshot.pngRepresentation
        let url = directory.appendingPathComponent("\(name).png")
        try data.write(to: url, options: .atomic)

        guard let image = UIImage(data: data), let cgImage = image.cgImage else {
            XCTFail("The \(name) screenshot is not a readable PNG.")
            return
        }
        XCTAssertEqual(
            cgImage.width,
            storeSize.width,
            "\(name).png must be captured at native \(storeSize.width) px width."
        )
        XCTAssertEqual(
            cgImage.height,
            storeSize.height,
            "\(name).png must be captured at native \(storeSize.height) px height."
        )
    }

    /// Let SwiftUI finish the route transition, the pager scroll and the
    /// one-shot entrance animations before the frame is taken.
    private func settle(_ seconds: TimeInterval = 0.5) {
        Thread.sleep(forTimeInterval: seconds)
    }

    private func waitUntilHittable(
        _ element: XCUIElement,
        timeout: TimeInterval = 10
    ) -> Bool {
        let expectation = XCTNSPredicateExpectation(
            predicate: NSPredicate(format: "isHittable == true"),
            object: element
        )
        return XCTWaiter().wait(for: [expectation], timeout: timeout) == .completed
    }

    // MARK: - Environment

    /// The screenshot run is only valid on the two App Store phone sizes.
    private func currentStoreSize() throws -> StoreSize {
        let screenshot = XCUIScreen.main.screenshot()
        guard let image = UIImage(data: screenshot.pngRepresentation),
              let cgImage = image.cgImage
        else {
            throw XCTSkip("Could not read the simulator screen size.")
        }
        let match = Self.storeSizes.first {
            $0.width == cgImage.width && $0.height == cgImage.height
        }
        guard let match else {
            throw XCTSkip(
                "Store screenshots need a 1320×2868 or 1242×2688 simulator; "
                    + "this screen is \(cgImage.width)×\(cgImage.height)."
            )
        }
        return match
    }

    /// `ios/AppStore/screenshots`, derived from this file's compiled path.
    private static var outputRoot: URL {
        URL(fileURLWithPath: #filePath)
            .deletingLastPathComponent() // LetterBucketsUITests
            .deletingLastPathComponent() // ios
            .appendingPathComponent("AppStore/screenshots", isDirectory: true)
    }
}
