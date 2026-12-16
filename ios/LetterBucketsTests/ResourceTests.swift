import XCTest
import UIKit
@testable import LetterBuckets

/// Resource-level checks that the shipped app has what a store build needs:
/// the four Nunito faces registered, a complete five-language string catalog,
/// a 1024×1024 opaque app icon, the privacy manifest and the paper launch
/// background.
///
/// The unit target is hosted by the app, so `Bundle(for:)` on an app class
/// finds the app bundle (content, fonts, compiled catalogs and privacy manifest)
/// rather than the test bundle.
final class ResourceTests: XCTestCase {
    private var appBundle: Bundle { Bundle(for: ContentBundleAnchor.self) }

    override func setUp() {
        super.setUp()
        L10n.reset()
    }

    override func tearDown() {
        L10n.reset()
        super.tearDown()
    }

    // MARK: - Fonts

    func testEveryNunitoFaceIsBundledAndResolvable() {
        let faces = [
            "Nunito-Regular",
            "Nunito-SemiBold",
            "Nunito-Bold",
            "Nunito-ExtraBold"
        ]

        for face in faces {
            XCTAssertNotNil(
                UIFont(name: face, size: 16),
                "\(face).ttf must be bundled in UIAppFonts."
            )
        }

        let fonts = appBundle.object(forInfoDictionaryKey: "UIAppFonts") as? [String]
        XCTAssertEqual(
            Set(fonts ?? []),
            Set(faces.map { "\($0).ttf" }),
            "UIAppFonts must list exactly the four Nunito TTFs."
        )
    }

    // MARK: - String catalog

    /// Every key the web catalog ships. Task 17 ports all 108, including the
    /// copy that is not currently shown by a native screen.
    private static let webKeys = [
        "app_name", "tagline", "play", "levels", "level_number", "level_done",
        "level_current", "level_locked", "word_book", "settings", "back", "next",
        "close", "chapters", "chapter_home", "chapter_farm", "chapter_town",
        "chapter_nature", "chapter_world", "finish_level_first", "words_unlocked",
        "words", "language", "sound", "for_grownups", "hold_to_reset",
        "reset_progress", "about", "about_note", "how_to_play",
        "level_locked_in_language", "reset_done", "on", "off", "coach_bucket",
        "coach_tile", "got_it", "install_hint", "dismiss", "update_ready",
        "update_now", "word_of", "back_to_buckets", "hint", "hear_word",
        "word_complete", "letter_placed", "try_another", "letter_selected",
        "level_complete", "you_did_it", "next_level", "back_to_levels",
        "chapter_stamp", "open_word", "word_done_label", "word_locked",
        "hear_word_named", "empty_slot", "letter_label", "empty_letter_slot",
        "letter_tile", "letter_tiles", "mode", "mode_easy", "mode_easy_desc",
        "mode_medium", "mode_medium_desc", "mode_hard", "mode_hard_desc",
        "hints_automatic_free", "hints_left", "progress", "words_correct",
        "words_first_try", "words_with_mistakes", "correct_letters",
        "wrong_letters", "letters", "accuracy", "per_chapter", "chapter_n",
        "no_progress_yet", "music", "sfx", "voice", "package_1", "package_2",
        "package_locked", "package_3", "package_3_locked", "packages",
        "voice_choice", "voice_choice_hint", "preparing_game", "download_failed",
        "downloading_package", "album", "album_progress", "sticker_aria",
        "sticker_empty", "badge_star", "badge_firsttry", "badge_nohints",
        "badge_helpfree", "badge_not_yet", "sticker_new", "badges_new"
    ]

    private static let nativeKeys = [
        "world", "world1", "world2", "world3",
        "downloadAllWorlds", "downloadAllWorldsGrownups", "downloadIntro",
        "downloadNeedsPreparing", "downloadDownloading", "downloadReady",
        "downloadStopped", "downloadAgain", "download", "retry", "offline",
        "downloadingEllipsis", "preparingWorld", "gameCenter", "connected",
        "notConnectedYet", "achievements", "connectGameCenter", "about",
        "licenses", "resetAccessibleHint"
    ]

    func testTheCatalogHasEveryWebAndNativeKeyInAllFiveLanguages() throws {
        let languages = ["en", "it", "ro", "de", "ru"]
        let tables = try languages.reduce(into: [String: [String: String]]()) { tables, language in
            tables[language] = try strings(for: language)
        }

        let english = try XCTUnwrap(tables["en"])
        XCTAssertGreaterThanOrEqual(
            english.count,
            160,
            "The catalog must carry the 108 web keys, the native keys and 46 achievement strings."
        )

        for key in Self.webKeys { XCTAssert(english[key] != nil, "Missing web key “\(key)”.") }
        for key in Self.nativeKeys { XCTAssert(english[key] != nil, "Missing native key “\(key)”.") }
        for achievement in AchievementCatalog.all {
            XCTAssertNotNil(english[achievement.titleKey], "Missing “\(achievement.titleKey)”.")
            XCTAssertNotNil(
                english[achievement.descriptionKey],
                "Missing “\(achievement.descriptionKey)”."
            )
        }

        for language in languages {
            let table = try XCTUnwrap(tables[language])
            XCTAssertEqual(
                Set(table.keys),
                Set(english.keys),
                "\(language) must translate exactly the keys English ships."
            )

            for (key, value) in table {
                XCTAssertFalse(
                    value.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty,
                    "\(language) leaves “\(key)” empty."
                )
                XCTAssertNotEqual(
                    value,
                    key,
                    "\(language) falls back to the raw key “\(key)”."
                )
                XCTAssertFalse(
                    value.contains("{"),
                    "\(language) still contains a web placeholder in “\(key)”: \(value)"
                )
            }
        }
    }

    func testTheLocalizationHelperReadsTheShippedCatalog() {
        XCTAssertEqual(L10n.string("app_name"), "Letter Buckets")
        XCTAssertTrue(
            L10n.format("level_number", 7).contains("7"),
            "The level-number format must interpolate its argument."
        )
        XCTAssertNotEqual(
            L10n.string("offline"),
            "offline",
            "The helper must return the catalog value, never the raw key."
        )
    }

    /// The in-app language setting, not the process locale, selects the UI
    /// bundle. This is the mechanism the Settings picker relies on.
    func testTheLocalizationHelperFollowsTheInAppLanguage() {
        L10n.setLanguage(.it)
        XCTAssertEqual(L10n.string("settings"), "Impostazioni")
        XCTAssertEqual(L10n.format("level_number", 3), "Livello 3")

        L10n.setLanguage(.ru)
        XCTAssertEqual(L10n.string("settings"), "Настройки")
        XCTAssertEqual(L10n.string("word_book"), "Книга слов")

        L10n.setLanguage(.ro)
        XCTAssertEqual(L10n.string("settings"), "Setări")

        L10n.setLanguage(.de)
        XCTAssertEqual(L10n.string("settings"), "Einstellungen")

        L10n.setLanguage(.en)
        XCTAssertEqual(L10n.string("settings"), "Settings")
    }

    /// A translation may reorder arguments, but it must never drop or change a
    /// placeholder. A missing `%lld` would crash the first screen that formats
    /// it, and a translated `%@` for an integer would do the same.
    func testEveryTranslationKeepsTheEnglishFormatPlaceholders() throws {
        let tables = try ["en", "it", "ro", "de", "ru"].reduce(into: [String: [String: String]]()) {
            $0[$1] = try strings(for: $1)
        }
        let english = try XCTUnwrap(tables["en"])
        let pattern = try NSRegularExpression(pattern: "%(?:\\d+\\$)?(?:lld|@|%)")

        for (key, source) in english {
            let sourceTypes = placeholderTypes(source, pattern: pattern).filter { $0 != "%" }
            for language in ["it", "ro", "de", "ru"] {
                let value = try XCTUnwrap(tables[language]?[key])
                let types = placeholderTypes(value, pattern: pattern).filter { $0 != "%" }
                XCTAssertEqual(
                    types,
                    sourceTypes,
                    "\(language) changes the format placeholders of “\(key)”: \(value)"
                )
            }
        }
    }

    private func placeholderTypes(_ value: String, pattern: NSRegularExpression) -> [String] {
        let range = NSRange(value.startIndex..., in: value)
        return pattern.matches(in: value, range: range).compactMap { match in
            guard match.numberOfRanges > 1,
                  let typeRange = Range(match.range(at: 1), in: value)
            else { return nil }
            return String(value[typeRange])
        }
    }

    // MARK: - App icon

    func testTheAppIconIsA1024PixelOpaqueImage() throws {
        let testBundle = Bundle(for: ResourceTests.self)
        let folder = try XCTUnwrap(
            testBundle.url(forResource: "AppIcon", withExtension: "appiconset"),
            "The AppIcon.appiconset folder must be a test resource."
        )
        let contentsURL = folder.appendingPathComponent("Contents.json")
        let contents = try XCTUnwrap(
            try JSONSerialization.jsonObject(with: Data(contentsOf: contentsURL)) as? [String: Any]
        )
        let images = try XCTUnwrap(contents["images"] as? [[String: Any]])
        let entry = try XCTUnwrap(images.first)
        let filename = try XCTUnwrap(entry["filename"] as? String, "The icon entry needs a filename.")

        let imageURL = folder.appendingPathComponent(filename)
        let image = try XCTUnwrap(UIImage(contentsOfFile: imageURL.path))
        let cgImage = try XCTUnwrap(image.cgImage)

        XCTAssertEqual(cgImage.width, 1024)
        XCTAssertEqual(cgImage.height, 1024)

        let opaque: Set<CGImageAlphaInfo> = [.none, .noneSkipFirst, .noneSkipLast]
        XCTAssertTrue(
            opaque.contains(cgImage.alphaInfo),
            "The App Store icon must not have an alpha channel (got \(cgImage.alphaInfo.rawValue))."
        )
    }

    // MARK: - Launch and privacy

    func testTheLaunchScreenUsesThePaperBackground() {
        let launch = appBundle.object(forInfoDictionaryKey: "UILaunchScreen") as? [String: Any]
        XCTAssertEqual(
            launch?["UIColorName"] as? String,
            "LaunchBackground",
            "UILaunchScreen must name the paper LaunchBackground colour."
        )

        XCTAssertNotNil(
            UIColor(named: "LaunchBackground", in: appBundle, compatibleWith: nil),
            "The LaunchBackground colour asset must exist."
        )
        XCTAssertEqual(
            appBundle.object(forInfoDictionaryKey: "UIUserInterfaceStyle") as? String,
            "Light",
            "Letter Buckets is a light-only paper app."
        )
    }

    func testThePrivacyManifestDeclaresNoTrackingAndTheUserDefaultsReason() throws {
        let url = try XCTUnwrap(
            appBundle.url(forResource: "PrivacyInfo", withExtension: "xcprivacy"),
            "PrivacyInfo.xcprivacy must be copied into the app bundle."
        )
        let manifest = try XCTUnwrap(
            try PropertyListSerialization.propertyList(
                from: Data(contentsOf: url),
                format: nil
            ) as? [String: Any]
        )

        XCTAssertEqual(manifest["NSPrivacyTracking"] as? Bool, false)
        XCTAssertEqual(
            (manifest["NSPrivacyCollectedDataTypes"] as? [Any])?.count,
            0,
            "Letter Buckets collects no data."
        )
        XCTAssertEqual((manifest["NSPrivacyTrackingDomains"] as? [Any])?.count, 0)

        let accessed = try XCTUnwrap(manifest["NSPrivacyAccessedAPITypes"] as? [[String: Any]])
        let defaults = try XCTUnwrap(
            accessed.first {
                $0["NSPrivacyAccessedAPIType"] as? String
                    == "NSPrivacyAccessedAPICategoryUserDefaults"
            },
            "The save uses UserDefaults; the manifest must declare it."
        )
        XCTAssertEqual(
            defaults["NSPrivacyAccessedAPITypeReasons"] as? [String],
            ["CA92.1"]
        )
    }

    // MARK: - Chapter label stickers

    func testEveryWorldAndChapterHasALabelSticker() {
        for world in WorldID.allCases {
            for chapter in 1...ProgressRules.chapterCount {
                let name = ChapterStyle.assetName(for: world, chapter: chapter)
                let image = UIImage(named: name, in: appBundle, compatibleWith: nil)
                XCTAssertNotNil(image, "Missing chapter label asset \(name).")
                XCTAssertGreaterThanOrEqual(
                    image?.size.width ?? 0,
                    256,
                    "\(name) must be at least 256 px."
                )
            }
        }
    }

    func testChapterStyleOutOfRangeFallsBackToTheFirstChapter() {
        XCTAssertEqual(ChapterStyle.assetName(for: .p1, chapter: 0), "chapter_p1_1")
        XCTAssertEqual(ChapterStyle.assetName(for: .p3, chapter: 99), "chapter_p3_1")
        XCTAssertEqual(ChapterStyle.assetName(for: .p2, chapter: 3), "chapter_p2_3")
    }

    // MARK: - Helpers

    private func strings(for language: String) throws -> [String: String] {
        let path = try XCTUnwrap(
            appBundle.path(forResource: language, ofType: "lproj"),
            "The app bundle must contain \(language).lproj."
        )
        let languageBundle = try XCTUnwrap(Bundle(path: path))
        let url = try XCTUnwrap(
            languageBundle.url(forResource: "Localizable", withExtension: "strings"),
            "\(language).lproj must contain a compiled Localizable.strings."
        )
        return try XCTUnwrap(
            NSDictionary(contentsOf: url) as? [String: String],
            "\(language) Localizable.strings must be a string dictionary."
        )
    }
}
