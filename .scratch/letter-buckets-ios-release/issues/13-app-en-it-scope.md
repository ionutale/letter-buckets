# 13: Limit the app to English and Italian for 1.0

**What to build:** v1.0 exposes only English and Italiano. The language picker offers just those two; a device set to RO/DE/RU starts in English; a saved parked language from a dev build opens in English without deleting its parked progress. All five translations stay in the string catalog, and the parked languages' work remains in the repo, off, ready for ticket 16.

**Blocked by:** None (run after 12 in practice).

**Status:** done

- [x] A single release-language list `[.en, .it]` drives the picker and the system default; parked device languages resolve to English.
- [x] A saved parked language normalizes to English on load and keeps the parked progress data intact.
- [x] The language picker shows English and Italiano only; parked rows are absent; layout and UI tests are updated.
- [x] `Localizable.xcstrings` keeps all five translations; resource catalog tests still validate them.
- [x] EN/IT About/Licenses copy no longer promises Romanian “in the 1.0 release” (future-update wording); parked translations are left parked.
- [x] Full unit suite + focused settings/localization UI tests green.
- [x] Commit only ticket files; no TTS or unrelated work.


## Test note

- `python3 -c 'import json; json.load(open("ios/LetterBuckets/Resources/Localizable.xcstrings")); print("json ok")'` → `json ok`.
- Orchestrator validation on iPhone 16 Pro iOS 18.5: unit `194 tests, 0 failures` (`** TEST SUCCEEDED **`), including the three new AppModelTests (release scope, parked device default, parked save normalization with progress preserved). The obsolete RO/DE/RU `systemDefault` assertions in `ContentBundleTests.testLanguagesExposeNativeNamesAndASystemDefault` were updated to expect `.en` by the orchestrator.
- Focused UI suite (SettingsTests, LocalizationTests, TypographyTests): `13 tests, 0 failures` (`** TEST SUCCEEDED **`); new `LocalizationTests.testAParkedSavedLanguageStartsInEnglish` passes.
- Committed with ticket 13 (no TTS or unrelated files staged).
