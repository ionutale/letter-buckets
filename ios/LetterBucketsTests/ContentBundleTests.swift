import XCTest
@testable import LetterBuckets

final class ContentBundleTests: XCTestCase {
    private static let wordLengths = 3...8

    private var content: ContentBundle!

    /// The unit target is hosted by the app, so the app bundle is the one that
    /// carries `Content/`. Ask for it by a class anchor instead of trusting the
    /// test bundle, which never contains the generated folder.
    private var appBundle: Bundle { Bundle(for: ContentBundleAnchor.self) }

    override func setUpWithError() throws {
        content = try ContentLoader.load(bundle: appBundle)
    }

    // MARK: - Shape

    func testBundledContentHasEveryLanguageWorldLevelAndWord() throws {
        XCTAssertEqual(content.version, 1)
        // The bundle exports only the released locales; the parked catalog
        // stays in AppLanguage for save compatibility and resource tests.
        XCTAssertEqual(content.locales.count, AppLanguage.releaseCases.count)
        XCTAssertEqual(Set(content.locales.map(\.language)), Set(AppLanguage.releaseCases))

        for language in AppLanguage.releaseCases {
            let locale = try XCTUnwrap(content.locale(language), "Missing locale \(language.rawValue)")
            XCTAssertEqual(locale.worlds.count, 3)
            XCTAssertEqual(Set(locale.worlds.map(\.id)), Set(WorldID.allCases))

            for world in locale.worlds {
                XCTAssertEqual(world.levels.count, 50, "\(language.rawValue)/\(world.id.rawValue) levels")
                XCTAssertEqual(world.levels.map(\.id), Array(1...50), "\(language.rawValue)/\(world.id.rawValue) level ids")

                for level in world.levels {
                    XCTAssertEqual(level.words.count, 3, "\(language.rawValue)/\(world.id.rawValue)/\(level.id) words")
                }
            }

            let entries = locale.worlds.flatMap(\.levels).flatMap(\.words)
            XCTAssertEqual(entries.count, 450, "\(language.rawValue) entries")
        }
    }

    func testEveryLanguageExposesFiveChapterNamesPerWorld() throws {
        for language in AppLanguage.releaseCases {
            for world in WorldID.allCases {
                let worldContent = try XCTUnwrap(content.world(world, language: language))
                XCTAssertEqual(worldContent.chapters.count, 5, "\(language.rawValue)/\(world.rawValue) chapters")

                let names = try (1...5).map { chapter in
                    try XCTUnwrap(
                        content.chapterName(world: world, language: language, chapter: chapter),
                        "Missing chapter \(chapter) in \(language.rawValue)/\(world.rawValue)"
                    )
                }
                XCTAssertTrue(names.allSatisfy { !$0.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty })
                XCTAssertEqual(Set(names).count, 5, "Duplicate chapter names in \(language.rawValue)/\(world.rawValue)")
            }
        }
    }

    /// R62: the save layer no longer keeps a second narrator allow-list.
    /// `AppModel` repairs a stored id against this catalogue, so the model's
    /// fresh-save seed must still name the export's default narrator.
    func testTheFreshSaveVoiceSeedMatchesTheBundledDefaultNarrator() {
        XCTAssertEqual(
            content.voices.first(where: \.isDefault)?.id,
            Settings.defaultVoice,
            "Update Settings.defaultVoice when the content's default narrator changes."
        )
    }

    func testVoicesAreTheFiveItalianNarrators() throws {
        XCTAssertEqual(content.voices.count, 5)
        XCTAssertEqual(Set(content.voices.map(\.language)), [.it])
        XCTAssertEqual(content.voices.filter(\.isDefault).count, 1)
        XCTAssertEqual(content.voices.first(where: \.isDefault)?.id, "narratrice")

        let italian = content.voices(for: .it)
        XCTAssertEqual(italian.count, 5)
        XCTAssertTrue(italian.allSatisfy { $0.language == .it })
        XCTAssertEqual(Set(italian.map(\.id)), ["narratrice", "chiara", "marco", "lucia", "giovane"])
    }

    // MARK: - Words

    func testWordsAreUniqueUppercaseAndInsideTheLocaleAlphabet() throws {
        for language in AppLanguage.releaseCases {
            let alphabet = Set(language.alphabet)

            for world in WorldID.allCases {
                for levelNumber in 1...50 {
                    let level = try XCTUnwrap(content.level(world: world, language: language, level: levelNumber))
                    let words = level.words.map(\.word)

                    XCTAssertEqual(
                        Set(words).count,
                        words.count,
                        "Duplicate words in \(language.rawValue)/\(world.rawValue)/\(levelNumber): \(words)"
                    )

                    for word in words {
                        let context = "\(language.rawValue)/\(world.rawValue)/\(levelNumber) \(word)"
                        XCTAssertEqual(word, word.uppercased(), "Not uppercase: \(context)")
                        XCTAssertTrue(Self.wordLengths.contains(word.count), "Bad length: \(context)")
                        XCTAssertTrue(
                            word.allSatisfy(alphabet.contains),
                            "Letter outside the \(language.rawValue) alphabet: \(context)"
                        )
                    }
                }
            }
        }
    }

    func testEveryWordHasAudioForTheLocaleNarrators() throws {
        for language in AppLanguage.releaseCases {
            let voiceIDs = language == .it
                ? content.voices(for: .it).map(\.id)
                : ["default"]

            for world in WorldID.allCases {
                for levelNumber in 1...50 {
                    let level = try XCTUnwrap(content.level(world: world, language: language, level: levelNumber))
                    for word in level.words {
                        for voiceID in voiceIDs {
                            XCTAssertNotNil(
                                word.audio[voiceID],
                                "Missing \(voiceID) audio for \(language.rawValue)/\(world.rawValue)/\(levelNumber)/\(word.id)"
                            )
                        }
                    }
                }
            }
        }
    }

    // MARK: - Assets

    func testEveryBundledWorldOneAssetExists() throws {
        for language in AppLanguage.releaseCases {
            for levelNumber in 1...50 {
                let level = try XCTUnwrap(content.level(world: .p1, language: language, level: levelNumber))
                let paths = [level.plate, level.sticker]
                    + level.words.flatMap { [$0.clue] + Array($0.audio.values) }

                for path in paths {
                    XCTAssertNotNil(
                        ContentLoader.assetURL(for: path, in: appBundle),
                        "Missing world 1 asset \(path) for \(language.rawValue)/\(levelNumber)"
                    )
                }
            }
        }
    }

    func testLaterWorldsCarryContentEvenWithoutBundledAssets() throws {
        for language in AppLanguage.releaseCases {
            for world in [WorldID.p2, .p3] {
                let worldContent = try XCTUnwrap(content.world(world, language: language))

                XCTAssertEqual(worldContent.levels.count, 50)
                XCTAssertEqual(worldContent.chapters.count, 5)

                for level in worldContent.levels {
                    XCTAssertFalse(level.theme.isEmpty)
                    XCTAssertFalse(level.plate.isEmpty)
                    XCTAssertFalse(level.sticker.isEmpty)
                    XCTAssertEqual(level.words.count, 3)
                    XCTAssertTrue(level.words.allSatisfy { !$0.clue.isEmpty && !$0.audio.isEmpty })
                }
            }
        }

        // Worlds 2 and 3 ship as downloadable packs; their flat, pack-relative
        // paths must not resolve against the app bundle.
        let p2 = try XCTUnwrap(content.level(world: .p2, language: .en, level: 1))
        XCTAssertNil(ContentLoader.assetURL(for: p2.plate, in: appBundle))
        XCTAssertNil(ContentLoader.assetURL(for: p2.words[0].clue, in: appBundle))
    }

    // MARK: - Failure surface

    func testMissingContentProducesAReadableError() {
        // The unit-test bundle never contains the generated folder.
        let testBundle = Bundle(for: ContentBundleTests.self)

        XCTAssertThrowsError(try ContentLoader.load(bundle: testBundle)) { error in
            guard let contentError = error as? ContentError else {
                return XCTFail("Expected ContentError, got \(type(of: error)): \(error)")
            }

            guard case .missingContent = contentError else {
                return XCTFail("Expected missingContent, got \(contentError)")
            }

            XCTAssertFalse(contentError.message.isEmpty)
            XCTAssertTrue(contentError.message.lowercased().contains("content"))
            XCTAssertFalse(contentError.detail.isEmpty)
        }
    }

    func testDamagedContentProducesAReadableErrorInsteadOfCrashing() {
        let duplicateLocale = Data("""
        {
          "version": 1,
          "locales": [
            { "language": "en", "worlds": [] },
            { "language": "en", "worlds": [] }
          ],
          "voices": []
        }
        """.utf8)

        XCTAssertThrowsError(try ContentLoader.decode(duplicateLocale)) { error in
            guard let contentError = error as? ContentError else {
                return XCTFail("Expected ContentError, got \(type(of: error)): \(error)")
            }

            guard case let .invalidContent(detail) = contentError else {
                return XCTFail("Expected invalidContent, got \(contentError)")
            }

            XCTAssertTrue(detail.contains("Duplicate locale"), detail)
            XCTAssertFalse(contentError.message.isEmpty)
        }

        XCTAssertThrowsError(try ContentLoader.decode(Data("not json".utf8))) { error in
            guard case .invalidContent = error as? ContentError else {
                return XCTFail("Expected invalidContent, got \(error)")
            }
        }
    }

    // MARK: - Supporting types

    func testWorldIDsExposeStableFoldersAndSuccessors() {
        XCTAssertEqual(WorldID.allCases.map(\.number), [1, 2, 3])
        XCTAssertEqual(WorldID.allCases.map(\.assetFolder), ["p1", "p2", "p3"])
        XCTAssertEqual(WorldID.p1.next, .p2)
        XCTAssertEqual(WorldID.p2.next, .p3)
        XCTAssertNil(WorldID.p3.next)
    }

    func testLanguagesExposeNativeNamesAndASystemDefault() {
        XCTAssertEqual(AppLanguage.allCases.map(\.nativeName), ["English", "Italiano", "Română", "Deutsch", "Русский"])
        XCTAssertEqual(AppLanguage.systemDefault(preferredLanguages: ["it-IT"]), .it)
        // Parked languages are off in 1.0: a device or saved language in
        // RO/DE/RU falls back to English.
        XCTAssertEqual(AppLanguage.systemDefault(preferredLanguages: ["ro-MD"]), .en)
        XCTAssertEqual(AppLanguage.systemDefault(preferredLanguages: ["de-AT"]), .en)
        XCTAssertEqual(AppLanguage.systemDefault(preferredLanguages: ["ru-RU"]), .en)
        XCTAssertEqual(AppLanguage.systemDefault(preferredLanguages: ["fr-FR", "en-GB"]), .en)
        XCTAssertEqual(AppLanguage.systemDefault(preferredLanguages: []), .en)
    }
}
