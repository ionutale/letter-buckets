# Letter Buckets — native iOS

A native SwiftUI port of the Letter Buckets word game: 150 levels in three
worlds, English and Italian with five Italian narrators, a sticker album and 23
Game Center achievements. iPhone portrait and iPad (all orientations), light
paper-and-ink appearance, iOS 17.0+.

The web game remains at <https://letter-buckets.aiu-media.com>. Generated
content and worlds 2–3 packs are produced by the repository scripts and are not
edited from this folder.

## Requirements

- Xcode with an iOS 18.5 simulator runtime.
- [XcodeGen](https://github.com/yonaskolb/XcodeGen): `brew install xcodegen`.
- `python3` (metadata validator, standard library only).
- A paid Apple Developer team (`V3YLAFRD23`) for device/archive signing.
- `LetterBuckets.xcodeproj` is generated; edit `project.yml`, not the project
  file.

## Generate and build

The generated content and the puzzle fixtures are gitignored, so build them
before XcodeGen sees the tree (R16):

```bash
pnpm ios:content      # Generate/Content: content.json + world 1 assets
pnpm ios:fixtures     # Generate/Fixtures: web puzzle parity fixtures
cd ios
xcodegen generate
xcodebuild build \
  -project LetterBuckets.xcodeproj \
  -scheme LetterBuckets \
  -destination 'platform=iOS Simulator,name=iPhone 16 Pro,OS=18.5'
```

`pnpm ios:packs` builds the 12 optional world 2–3 packs (English plus the five
Italian narrators for each world); it is not needed for the app tests, which use
a deterministic offline pack client.

Debug builds disable code signing. Release uses automatic signing with the
team in `project.yml`.

### Voice freeze (post-launch release gate)

Development exports accept the voice clips currently on disk and print that the
freeze is not enforced. A frozen release passes a committed manifest so a
missing, extra or changed clip fails with its path and reason:

```bash
node scripts/build-ios-content.mjs --write-voice-manifest ios/voice-freeze.json
node scripts/build-ios-content.mjs --require-voice-freeze ios/voice-freeze.json
```

Generate the manifest only after the ticket 06 Romanian Gemini freeze and the
human listening sign-off. No manifest is committed yet. 1.0 does not enforce the
gate: Romanian is parked, so the freeze becomes a release gate only after the
post-launch Romanian pass. See
[`docs/ios/voice-freeze.md`](../docs/ios/voice-freeze.md) for the full workflow.

## Tests

The suite is deterministic and offline. Prefer a dedicated simulator so other
worktrees do not share it.

```bash
pnpm ios:content
pnpm ios:fixtures
cd ios
xcodebuild test \
  -project LetterBuckets.xcodeproj \
  -scheme LetterBuckets \
  -destination 'platform=iOS Simulator,id=<UDID>' \
  -only-testing:LetterBucketsTests \
  -only-testing:LetterBucketsUITests
```

- `LetterBucketsTests` — content/puzzle/progress/audio/downloads/Game Center/
  resources. 170+ unit tests.
- `LetterBucketsUITests` — launch, home, map, level, word panel, completion,
  collections, settings, localization, typography, screenshots.
- `ScreenshotTests` skips on any phone other than the two store sizes.
- `TypographyTests.testAnEightLetterWordFitsA320PointScreen` is meaningful on an
  iPhone SE-class device; it records the measured inline gap on whatever phone
  runs it.

## App Store packet

```bash
cd ios
./scripts/validate-metadata.py      # listings + screenshots + achievements
./scripts/capture-screenshots.sh    # refresh the 20 store PNGs
./scripts/archive.sh --dry-run      # resolve team/bundle/scheme/version
./scripts/archive.sh                # build/LetterBuckets.xcarchive + IPA
```

- Listings: 1.0 ships `AppStore/metadata/{en-US,it}/`; `ro`, `de-DE` and `ru`
  stay in the repo as parked translations. Shared decisions in
  `AppStore/metadata/store.json` (`locales` + `parked_locales`).
- Screenshots: `AppStore/screenshots/{locale}/{6.3-inch,13-inch}/`; the
  validator requires the 20 en-US/it PNGs, and the parked sets are kept but not
  checked.
- Achievements: `AppStore/achievements/*.png` (23 × 512×512), rows in
  `docs/ios/achievements.csv`; rebuild chapter/world icons with
  `scripts/generate-achievement-icons.py`.
- Export options: `ExportOptions.plist` (`app-store-connect`, automatic).
- Upload: `scripts/upload.md` (App Store Connect API key + altool; no secrets
  in the repo).
- Account/TestFlight/submission checklist: `docs/ios/account-checklist.md`.
- Packet overview and status: `docs/ios/app-store.md`.
- Review notes: `docs/ios/review-notes.txt`.

### Screenshot sizes and system chrome

| Folder     | Simulator             | Pixels      |
| ---------- | --------------------- | ----------- |
| `6.3-inch` | iPhone 16 Pro         | 1206 × 2622 |
| `13-inch`  | iPad Pro 13-inch (M4) | 2064 × 2752 |

The captures are full-screen at the exact native size, but the capture launch
passes `--ui-test-hide-system-ui`, which hides the status bar and home indicator
only for screenshots. The PNGs therefore contain only the app UI: no clock,
battery, carrier or home indicator. Normal launches and all other UI tests keep
the system chrome. See `docs/ios/app-store.md`.

Screenshots use only app UI: no frames, no captions, no marketing overlay. The
screenshot fixture finishes levels 1–9 with level 10 current, in each language;
the album fixture finishes levels 1–10 so the album matches the completed
chapter on the level-complete card.

## Launch arguments

UI tests and screenshots use one isolated save and an offline pack client:

| Argument                                | Effect                                                           |
| --------------------------------------- | ---------------------------------------------------------------- |
| `--ui-test`                             | isolated `letter-buckets.ui-test` save, silent audio, no network |
| `--ui-test-language=en\|it\|ro\|de\|ru` | seed the save and all chrome in that language                    |
| `--ui-test-no-hints`                    | disable the idle hint chain (layout/screenshot determinism)      |
| `--ui-test-hide-system-ui`              | hide the status bar and home indicator (capture only)            |
| `--ui-test-fast-hints`                  | 0.25 s idle chain for completion tests                           |
| `--ui-test-collected`                   | 12 levels finished, 36 words, 12 stickers, one mistake           |
| `--ui-test-settings`                    | Italian 12 + English 3 levels, for Settings/reset                |
| `--ui-test-chapter-ten`                 | levels 1–9 clean, level 10 open                                  |
| `--ui-test-screenshot`                  | same as chapter ten, but stays on the home                       |
| `--ui-test-screenshot-complete`         | level 10 open with its completion card                           |
| `--ui-test-screenshot-album`            | levels 1–10 finished, album after completion                     |
| `--ui-test-long-word`                   | level 9 open (SAUCEPAN, 8 letters)                               |
| `--ui-test-finished-level`              | level 1 reopened after completion                                |
| `--ui-test-two-gaps`                    | level 5 open with two-gap words                                  |
| `--ui-test-later-chapter`               | levels 1–40 cleared (chapter pager stress)                       |
| `--ui-test-ready-world-two`             | clean save plus a ready world-2 pack (review preview)            |
| `--ui-test-unready-world`               | world 2 preparation card over the map                            |

## Project layout

```text
LetterBuckets/
  App/          app entry, AppModel, router, routes
  Content/      bundle loader, content model
  Design/       theme, fonts, L10n, word-row layout, chapter style
  Downloads/    pack client, download manager, pack store
  GameCenter/   achievement catalog, GameKit client, service
  Model/        save, progress, puzzle, session, languages
  Resources/    Info.plist, privacy manifest, asset catalog, fonts
  UI/           home, map, level, word panel, completion, collections,
                settings, album
LetterBucketsTests/       unit tests
LetterBucketsUITests/     UI and screenshot tests
Generated/Content/        generated content (gitignored)
Generated/Fixtures/       parity fixtures (gitignored)
```

## Notes

- `project.yml` owns the generated `Info.plist`. Add keys there.
- All user-facing copy lives in `Resources/Localizable.xcstrings` in all five
  languages. `L10n` resolves against the in-app language, not the device
  locale, so the Settings picker switches chrome immediately.
- World 1 is bundled for English and Italian (all five Italian narrators).
  Worlds 2–3 download from the pack host and are optional; see
  `docs/ios/app-store.md`.
- The 23 achievement images are store-facing. Chapter/world icons use the
  exported sticker art and are rebuilt by
  `scripts/generate-achievement-icons.py`; milestones keep the bucket/star art.
  If they are replaced, keep the ids, 512×512 RGB size and the CSV in sync.
- R73 (RO/DE/RU native copy review) remains a human review before submission.
- R75/R80 (small-screen inline target confirmation, pre-AppModel locale digits)
  remain for Task 19.
