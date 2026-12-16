import XCTest

/// The grown-ups area: language, Italian narrator, mode, sound, downloads,
/// Game Center, the three-second reset and the in-app About/licenses copy.
///
/// `--ui-test-settings` seeds a deterministic save with twelve finished Italian
/// levels (36 words), three finished English levels and the default settings.
/// That gives the reset something to clear in the language the test switches to
/// while other languages keep their progress. The pack client is offline, so the
/// download surface can prove its offline/retry state without the network.
final class SettingsTests: XCTestCase {
    override func setUpWithError() throws {
        continueAfterFailure = false
    }

    // MARK: - The whole grown-ups flow

    func testLanguageNarratorModeVolumeDownloadsResetAndGameCenter() {
        let app = launch(["--ui-test-settings"])
        openSettings(app)

        XCTAssertTrue(
            app.staticTexts["Settings"].waitForExistence(timeout: 10),
            "The gear shortcut must open the real settings screen, not a placeholder."
        )
        XCTAssertFalse(
            app.buttons["settings.narrator.chiara"].exists,
            "The narrator picker is Italian-only and must stay hidden in English."
        )

        // MARK: Language

        XCTAssertTrue(
            app.buttons["settings.language.en"].exists,
            "Settings must keep the English row in this release."
        )
        let italian = app.buttons["settings.language.it"]
        XCTAssertTrue(
            italian.waitForExistence(timeout: 5),
            "Settings must offer Italiano alongside English."
        )
        for code in ["ro", "de", "ru"] {
            XCTAssertFalse(
                app.buttons["settings.language.\(code)"].exists,
                "The parked language row \(code) must stay out of the 1.0 picker."
            )
        }
        italian.tap()
        XCTAssertEqual(
            italian.value as? String,
            "Selezionato",
            "Switching to Italiano must mark the Italian row as selected."
        )
        XCTAssertEqual(
            element(app, "settings.title").label,
            "Impostazioni",
            "The in-app language picker must switch the Settings chrome immediately."
        )

        app.buttons["settings.back"].tap()
        let languageShortcut = app.buttons["home.language"]
        XCTAssertTrue(languageShortcut.waitForExistence(timeout: 5))
        XCTAssertEqual(
            languageShortcut.label,
            "Lingua, Italiano",
            "The home language shortcut must follow the settings choice."
        )

        let play = app.buttons["home.play"]
        XCTAssertTrue(
            play.label.contains("Animali del bosco"),
            "The home copy must switch to Italian content: \(play.label)"
        )
        XCTAssertTrue(
            app.buttons["home.words"].label.contains("36 di 150 parole"),
            "Italian keeps its own saved progress while English is untouched: "
                + app.buttons["home.words"].label
        )

        openSettings(app)

        // MARK: Narrator

        scrollTo(app, "settings.narrator.chiara")
        let chiara = app.buttons["settings.narrator.chiara"]
        chiara.tap()
        XCTAssertEqual(
            chiara.value as? String,
            "Selezionato",
            "Tapping a narrator row must select it."
        )
        XCTAssertTrue(
            element(app, "settings.narrator.current").label.contains("Maestra Chiara"),
            "The current narrator line must name the selection."
        )
        XCTAssertTrue(
            element(app, "settings.narrator.preview").label.contains("Anteprima di Maestra Chiara"),
            "Tapping a narrator row must play its preview and say so."
        )

        // MARK: Mode

        scrollTo(app, "settings.mode.hard")
        let hard = app.buttons["settings.mode.hard"]
        hard.tap()
        XCTAssertEqual(
            hard.value as? String,
            "Selezionato",
            "The mode cards must persist the chosen mode."
        )

        // MARK: Sound

        scrollTo(app, "settings.volume.music")
        XCTAssertTrue(
            app.switches["settings.sound.toggle"].exists,
            "The sound section needs a master sound toggle."
        )
        for channel in ["music", "voice", "sfx"] {
            XCTAssertTrue(
                app.sliders["settings.volume.\(channel)"].exists,
                "The sound section needs a \(channel) volume slider."
            )
        }

        let music = app.sliders["settings.volume.music"]
        music.adjust(toNormalizedSliderPosition: 0.4)
        let volumeLabel = element(app, "settings.volume.music.value").label
        XCTAssertNotEqual(
            volumeLabel,
            "100%",
            "Moving the music slider must change the stored volume."
        )

        // MARK: Download all worlds

        scrollTo(app, "settings.downloadAll")
        app.buttons["settings.downloadAll"].tap()

        let start = app.buttons["downloadWorlds.start"]
        XCTAssertTrue(
            start.waitForExistence(timeout: 5),
            "The grown-ups download screen must open from Settings."
        )
        XCTAssertTrue(
            element(app, "downloadWorlds.world.p2").exists,
            "Download all worlds must list world 2."
        )
        XCTAssertTrue(
            element(app, "downloadWorlds.world.p3").exists,
            "Download all worlds must list world 3."
        )
        XCTAssertEqual(
            element(app, "downloadWorlds.world.p2.name").label,
            "Mondo 2",
            "Each download row names its world."
        )
        XCTAssertEqual(
            element(app, "downloadWorlds.world.p3.name").label,
            "Mondo 3",
            "Each download row names its world."
        )

        // The fixture has world 1 only at level 12, so worlds 2 and 3 are still
        // locked. The row action is a pre-download and must work anyway.
        let worldTwoStatus = element(app, "downloadWorlds.world.p2.status")
        let worldThreeStatus = element(app, "downloadWorlds.world.p3.status")
        app.buttons["downloadWorlds.world.p2.retry"].tap()
        XCTAssertTrue(
            waitForLabel(worldTwoStatus, containing: "offline", timeout: 10),
            "A locked world's row action must start its pack: \(worldTwoStatus.label)"
        )
        XCTAssertFalse(
            worldThreeStatus.label.localizedCaseInsensitiveContains("offline"),
            "Downloading world 2 must not start world 3: \(worldThreeStatus.label)"
        )

        // The big action still prepares every world; it retries world 2 and
        // starts the still-missing world 3.
        start.tap()
        XCTAssertTrue(
            waitForLabel(worldThreeStatus, containing: "offline", timeout: 10),
            "Download all worlds must cover world 3: \(worldThreeStatus.label)"
        )
        XCTAssertTrue(
            app.buttons["downloadWorlds.world.p2.retry"].exists,
            "A failed world download must offer Try again."
        )
        XCTAssertTrue(
            app.buttons["downloadWorlds.world.p3.retry"].exists,
            "Every failed world download must offer Try again."
        )

        app.buttons["downloadWorlds.back"].tap()

        // MARK: Reset with a three-second hold

        scrollTo(app, "settings.reset")
        let reset = element(app, "settings.reset")
        XCTAssertTrue(reset.exists, "The reset hold control is missing.")
        reset.press(forDuration: 3.2)

        let homePlay = app.buttons["home.play"]
        XCTAssertTrue(
            homePlay.waitForExistence(timeout: 8),
            "A completed reset must return to the home."
        )
        XCTAssertEqual(
            app.buttons["home.language"].label,
            "Lingua, Italiano",
            "Reset keeps the chosen language."
        )
        XCTAssertTrue(
            app.buttons["home.words"].label.contains("0 di 150 parole"),
            "Reset clears the active language's words: \(app.buttons["home.words"].label)"
        )
        XCTAssertTrue(
            homePlay.label.contains("Animali domestici"),
            "Reset returns the Italian save to level 1: \(homePlay.label)"
        )

        // MARK: Preferences survive the reset

        openSettings(app)
        XCTAssertEqual(
            app.buttons["settings.language.it"].value as? String,
            "Selezionato",
            "Reset must keep the language."
        )
        scrollTo(app, "settings.narrator.chiara")
        XCTAssertEqual(
            app.buttons["settings.narrator.chiara"].value as? String,
            "Selezionato",
            "Reset must keep the narrator."
        )
        scrollTo(app, "settings.mode.hard")
        XCTAssertEqual(
            app.buttons["settings.mode.hard"].value as? String,
            "Selezionato",
            "Reset must keep the mode."
        )
        scrollTo(app, "settings.volume.music")
        XCTAssertEqual(
            element(app, "settings.volume.music.value").label,
            volumeLabel,
            "Reset must keep the audio volumes."
        )

        // MARK: Game Center

        scrollTo(app, "settings.gameCenter")
        let gameCenter = element(app, "settings.gameCenter")
        XCTAssertTrue(gameCenter.exists, "Settings must show a Game Center status row.")
        XCTAssertTrue(
            gameCenter.label.contains("Game Center"),
            "The Game Center row must name itself: \(gameCenter.label)"
        )
    }

    // MARK: - Reset hold cancellation

    /// The three-second hold is destructive, so a tap and a drag-away must both
    /// cancel the timer. The full hold in the main test proves the positive
    /// path; this test waits past three seconds to prove neither shortcut fires.
    func testResetCancelsOnAShortTapAndADragAway() {
        let app = launch(["--ui-test-settings"])
        openSettings(app)
        scrollTo(app, "settings.reset")

        let reset = element(app, "settings.reset")
        XCTAssertTrue(reset.isHittable, "The reset hold control is missing.")

        reset.tap()
        Thread.sleep(forTimeInterval: 3.4)
        XCTAssertTrue(
            app.staticTexts["Settings"].waitForExistence(timeout: 2),
            "A short tap must not reset progress."
        )
        XCTAssertTrue(
            element(app, "settings.reset").exists,
            "A short tap must leave the reset control in place."
        )

        let away = app.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.9))
        reset.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.5))
            .press(
                forDuration: 0.5,
                thenDragTo: away,
                withVelocity: .slow,
                thenHoldForDuration: 3.2
            )
        Thread.sleep(forTimeInterval: 0.3)
        XCTAssertTrue(
            app.staticTexts["Settings"].waitForExistence(timeout: 2),
            "Dragging off the reset capsule must cancel the hold, even while the finger keeps pressing."
        )
    }

    /// VoiceOver and Switch Control cannot perform a three-second hold. The
    /// separate reset control must ask for confirmation, and Cancel must leave
    /// progress untouched.
    func testAccessibleResetRequiresConfirmation() {
        let app = launch(["--ui-test-settings"])
        openSettings(app)
        scrollTo(app, "settings.reset.accessible")

        let reset = app.buttons["settings.reset.accessible"]
        XCTAssertTrue(reset.isHittable, "The accessible reset control is missing.")

        reset.tap()
        let alert = app.alerts.firstMatch
        XCTAssertTrue(alert.waitForExistence(timeout: 5), "Reset must ask for confirmation.")
        alert.buttons["Cancel"].tap()
        XCTAssertTrue(
            app.staticTexts["Settings"].waitForExistence(timeout: 3),
            "Cancel must keep the Settings screen."
        )
        XCTAssertTrue(reset.exists, "Cancel must keep the reset control.")

        reset.tap()
        XCTAssertTrue(alert.waitForExistence(timeout: 5))
        alert.buttons["Reset progress"].tap()

        XCTAssertTrue(
            app.buttons["home.play"].waitForExistence(timeout: 8),
            "Confirming the accessible reset must return to the home."
        )
        XCTAssertTrue(
            app.buttons["home.words"].label.contains("0 of 150 words"),
            "Confirming the accessible reset must clear the active language."
        )
    }

    /// App Review path: a ready world 2 pack can be previewed from the grown-ups
    /// download screen without unlocking it for the child.
    func testPreviewWorldTwoOpensItsMapWithoutUnlockingIt() {
        let app = launch(["--ui-test-ready-world-two"])
        openSettings(app)
        scrollTo(app, "settings.downloadAll")
        app.buttons["settings.downloadAll"].tap()

        let preview = app.buttons["downloadWorlds.world.p2.preview"]
        XCTAssertTrue(
            preview.waitForExistence(timeout: 5),
            "A ready world must offer the grown-ups Preview action."
        )
        preview.tap()

        XCTAssertTrue(
            app.staticTexts["Levels"].waitForExistence(timeout: 5),
            "Preview World 2 must open its level map."
        )
        XCTAssertTrue(
            app.buttons["map.level.1"].waitForExistence(timeout: 5),
            "Preview World 2 must offer its first level."
        )

        app.buttons["map.back"].tap()
        XCTAssertTrue(
            app.buttons["home.world.p2"].waitForExistence(timeout: 5),
            "Leaving preview must return to the home."
        )
        XCTAssertTrue(
            app.buttons["home.world.p2"].label.contains("Locked"),
            "Preview must not unlock world 2 for the child: "
                + app.buttons["home.world.p2"].label
        )
    }

    // MARK: - Narrator is Italian-only

    /// The narrator choice exists only for Italian. Every other language has no
    /// narrator section at all, so there is no empty gap where it would be.
    func testNarratorPickerAppearsOnlyForItalian() {
        let app = launch(["--ui-test-settings"])
        openSettings(app)

        XCTAssertTrue(
            app.buttons["settings.language.it"].waitForExistence(timeout: 10),
            "The language rows must be available."
        )

        for code in ["ro", "de", "ru"] {
            XCTAssertFalse(
                app.buttons["settings.language.\(code)"].exists,
                "The parked language row \(code) must stay out of the 1.0 picker."
            )
        }

        for code in ["en"] {
            app.buttons["settings.language.\(code)"].tap()
            XCTAssertFalse(
                app.buttons["settings.narrator.chiara"].exists,
                "The narrator rows must be hidden for \(code)."
            )
            XCTAssertFalse(
                element(app, "settings.narrator.current").exists,
                "The narrator summary must be hidden for \(code)."
            )
            XCTAssertFalse(
                app.staticTexts["Narrator"].exists,
                "The narrator section must not leave an empty gap for \(code)."
            )
        }

        app.buttons["settings.language.it"].tap()
        scrollTo(app, "settings.narrator.chiara")
        XCTAssertTrue(
            app.buttons["settings.narrator.chiara"].exists,
            "Italian must keep the narrator picker."
        )
        XCTAssertTrue(
            app.staticTexts["Narratore"].exists,
            "Italian must keep the localized narrator heading."
        )
    }

    // MARK: - Ready worlds

    /// Both packs ready: the action says so and is disabled. It must never offer
    /// a “Download again” that `ensurePack` would answer with an immediate
    /// return.
    func testBothWorldsReadyShowsAnAccurateDisabledAction() {
        let app = launch(["--ui-test-ready-worlds"])
        openSettings(app)
        scrollTo(app, "settings.downloadAll")
        app.buttons["settings.downloadAll"].tap()

        let start = app.buttons["downloadWorlds.start"]
        XCTAssertTrue(
            start.waitForExistence(timeout: 5),
            "The grown-ups download screen must open."
        )
        XCTAssertEqual(
            start.label,
            "All worlds ready",
            "A ready pack must not offer a download that does nothing."
        )
        XCTAssertFalse(start.isEnabled, "There is nothing left to download.")

        XCTAssertTrue(
            app.buttons["downloadWorlds.world.p2.preview"].waitForExistence(timeout: 5),
            "A ready world offers its preview action."
        )
        XCTAssertTrue(
            app.buttons["downloadWorlds.world.p3.preview"].exists,
            "Both ready worlds offer their preview action."
        )
        XCTAssertEqual(
            element(app, "downloadWorlds.status").label,
            "Worlds 2 and 3 are ready to play offline.",
            "The status copy must agree with the action."
        )
    }

    // MARK: - About and licenses
    func testAboutAndLicensesAreInAppText() {
        let app = launch([])
        openSettings(app)

        scrollTo(app, "settings.howToPlay")
        XCTAssertTrue(app.buttons["settings.howToPlay"].exists, "How to play is missing.")
        app.buttons["settings.howToPlay"].tap()
        XCTAssertTrue(
            element(app, "howToPlay.title").waitForExistence(timeout: 5),
            "How to play must open a sheet, even on a save past level 1."
        )
        XCTAssertTrue(
            app.descendants(matching: .any)
                .matching(NSPredicate(format: "label CONTAINS 'Tap a bucket'"))
                .firstMatch
                .waitForExistence(timeout: 3),
            "How to play must repeat the bucket coach step."
        )
        app.buttons["howToPlay.back"].tap()
        XCTAssertTrue(
            app.buttons["settings.howToPlay"].waitForExistence(timeout: 5),
            "Closing How to play must return to Settings."
        )

        scrollTo(app, "settings.about")
        app.buttons["settings.about"].tap()
        XCTAssertTrue(
            element(app, "about.title").waitForExistence(timeout: 5),
            "About must open in the app."
        )
        let about = element(app, "about.body").label
        for expected in ["AIU Media", "Nunito", "FLUX.2-klein", "Qwen3-TTS", "Stable Audio", "Gemini"] {
            XCTAssertTrue(
                about.contains(expected),
                "The About text must credit \(expected): \(about)"
            )
        }
        XCTAssertTrue(
            about.contains("English and Italian"),
            "The 1.0 About text must name the released languages: \(about)"
        )
        XCTAssertFalse(
            about.contains("1.0 release"),
            "The About text must not promise parked languages in the 1.0 release: \(about)"
        )
        XCTAssertTrue(
            about.contains("future"),
            "The About text must describe additional languages as planned for a future update: \(about)"
        )
        app.buttons["about.back"].tap()

        scrollTo(app, "settings.licenses")
        app.buttons["settings.licenses"].tap()
        XCTAssertTrue(
            element(app, "licenses.title").waitForExistence(timeout: 5),
            "Licenses must open in the app."
        )
        let licenses = element(app, "licenses.body").label
        for expected in [
            "SIL Open Font License",
            "FLUX.2-klein",
            "Qwen3-TTS",
            "Piper",
            "Stable Audio",
            "Gemini TTS",
        ] {
            XCTAssertTrue(
                licenses.contains(expected),
                "The licenses text must cover \(expected): \(licenses)"
            )
        }
        XCTAssertFalse(
            licenses.contains("1.0 release"),
            "The licenses text must not promise parked voices in the 1.0 release: \(licenses)"
        )
        XCTAssertTrue(
            licenses.contains("future"),
            "The licenses text must describe additional voices as planned for a future update: \(licenses)"
        )
        app.buttons["licenses.back"].tap()
    }

    // MARK: - Navigation helpers

    private func launch(_ extraArguments: [String]) -> XCUIApplication {
        let app = XCUIApplication()
        app.launchArguments = ["--ui-test"] + extraArguments
        app.launch()
        return app
    }

    private func openSettings(_ app: XCUIApplication) {
        let button = app.buttons["home.settings"]
        XCTAssertTrue(button.waitForExistence(timeout: 10), "The settings shortcut is missing.")
        button.tap()
    }

    private func scrollTo(_ app: XCUIApplication, _ identifier: String) {
        let target = element(app, identifier)
        var swipes = 0
        while !target.isHittable, swipes < 10 {
            app.swipeUp()
            swipes += 1
        }
        XCTAssertTrue(
            target.isHittable,
            "Could not scroll to \(identifier) after \(swipes) swipes."
        )
    }

    // MARK: - Element helpers

    private func element(_ app: XCUIApplication, _ identifier: String) -> XCUIElement {
        app.descendants(matching: .any).matching(identifier: identifier).firstMatch
    }

    private func waitForLabel(
        _ element: XCUIElement,
        containing text: String,
        timeout: TimeInterval
    ) -> Bool {
        let expectation = XCTNSPredicateExpectation(
            predicate: NSPredicate(format: "label CONTAINS[c] %@", text),
            object: element
        )
        return XCTWaiter().wait(for: [expectation], timeout: timeout) == .completed
    }
}
