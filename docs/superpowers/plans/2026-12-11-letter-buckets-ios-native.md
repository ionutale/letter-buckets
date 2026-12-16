# Letter Buckets Native iOS Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** Build a fully native SwiftUI iPhone and iPad version of Letter Buckets with all three 50-level worlds, five languages, five Italian narrators, native tap/drag/audio, downloadable worlds 2–3, local progress and Game Center, ready for internal TestFlight and the App Store.

**Architecture:** A native SwiftUI app in `ios/`, generated with XcodeGen and fed by a build-time export from the web content. World 1 assets are bundled; worlds 2–3 are immutable, checksummed packs downloaded per world, language and narrator. The puzzle engine mirrors the web's deterministic gaps, decoys and tray order; progress is local and Game Center mirrors it.

**Tech Stack:** Swift 5, SwiftUI, AVAudioPlayer/AVAudioSession, URLSession, CryptoKit, Game Center, XcodeGen, XCTest, XCUITest.

**Spec:** `docs/superpowers/specs/2026-12-11-letter-buckets-ios-native-design.md`

## Global Constraints

- Minimum iOS 17.0; iPhone portrait and iPad all orientations (`TARGETED_DEVICE_FAMILY = 1,2`); the iPad reuses the centered phone columns.
- Bundle identifier `com.aiu-media.letterbuckets.ios`; Apple team `V3YLAFRD23`; automatic signing in Release.
- SwiftUI only; no SpriteKit, no WKWebView, no Capacitor, no React Native, no third-party runtime dependencies.
- Three worlds `p1`/`p2`/`p3`, 50 levels each, three words per level, 450 word entries per language, five languages, five Italian narrators.
- World 1 assets are bundled in all five languages and all five narrators: 50 plates, 750 clue images, 1,350 clips, 50 stickers, SFX and music.
- Worlds 2–3 are downloaded per world, language and narrator: 50 plates, 150 clue images, 150 clips, 50 stickers = 400 files per pack; 18 possible packs.
- All content is generated from the web repo; never hand-edit a native word list or copy asset.
- The Romanian Gemini voice is complete for all 450 entries before the iOS content freeze; no MOSS clips may remain.
- 100 new stickers (50 per world) and ten real chapter names for worlds 2–3 in five languages.
- Paid upfront at $2.99 / €2.99; Games > Educational; age 4+; worldwide; store metadata in EN/IT/RO/DE/RU.
- No ads, IAP, accounts, analytics, tracking, external links or web views.
- Game Center: 23 achievements, silent authentication, no leaderboards.
- Privacy manifest declares no tracking and no collected data; `UserDefaults` reason `CA92.1`.
- Internal TestFlight first, then App Store. The user creates the App Store Connect record and uploads the build.
- `ios/Generated/` is gitignored and rebuilt from the web repo before building or archiving.

## Review Focus

- **Missing or corrupt content/pack:** a bad export or half-downloaded pack must show a readable preparation/error surface, never a crash or a blank board.
- **Audio interruptions and route changes:** phone calls, headphones, silent switch, backgrounding and foregrounding must pause and restore without overlapping or duplicating audio.
- **Download interruption, checksum failure and language switch:** a partial pack must never be used, a failed file must retry, and switching language/narrator must not lose progress or leave a world permanently stuck.
- **Save corruption and re-entry:** a corrupt save, leaving mid-level, backgrounding and re-entering must not lose progress or launder first-try/no-help evidence.
- **Small screen, long localization, Dynamic Type and VoiceOver:** an 8-letter word, 33-character Romanian theme and large text must not clip the word row or make a control unreachable.

---

## File Structure

```text
scripts/
  build-ios-content.mjs                 # content JSON + world 1 assets
  build-ios-content.test.mjs
  build-ios-packs.mjs                   # world 2–3 packs + manifests
  build-ios-packs.test.mjs
  build-puzzle-fixtures.mjs             # golden web puzzle fixtures
  validate-ios-store.py                 # App Store metadata limits
ios/
  project.yml
  ExportOptions.plist
  LetterBuckets/
    App/LetterBucketsApp.swift
    App/AppModel.swift
    App/AppRoute.swift
    Design/Theme.swift
    Model/AppLanguage.swift
    Model/WorldID.swift
    Model/ContentBundle.swift
    Model/Puzzle.swift
    Model/Random.swift
    Model/LevelSession.swift
    Model/ProgressStore.swift
    Model/SaveData.swift
    Content/ContentLoader.swift
    Content/ImageLoader.swift
    Audio/AudioEngine.swift
    Audio/AVAudioOutput.swift
    Audio/AudioSession.swift
    Downloads/PackManifest.swift
    Downloads/PackClient.swift
    Downloads/PackStore.swift
    Downloads/DownloadManager.swift
    GameCenter/AchievementCatalog.swift
    GameCenter/GameCenterClient.swift
    GameCenter/GameCenterService.swift
    UI/Home/HomeView.swift
    UI/Home/WorldSwitcher.swift
    UI/LevelMap/LevelMapView.swift
    UI/LevelMap/ChapterTabs.swift
    UI/LevelMap/LevelGrid.swift
    UI/Level/LevelView.swift
    UI/Level/BucketView.swift
    UI/WordPanel/WordPanelView.swift
    UI/WordPanel/LetterTileView.swift
    UI/WordPanel/SlotView.swift
    UI/WordPanel/TrayView.swift
    UI/WordBook/WordBookView.swift
    UI/Album/AlbumView.swift
    UI/Progress/ProgressView.swift
    UI/Settings/SettingsView.swift
    UI/Settings/DownloadWorldsView.swift
    UI/Completion/LevelCompleteView.swift
    UI/Coach/CoachMarkView.swift
    UI/Components/DownloadCard.swift
    Resources/Info.plist
    Resources/PrivacyInfo.xcprivacy
    Resources/Localizable.xcstrings
    Resources/Assets.xcassets
    Resources/Fonts/Nunito-*.ttf
  LetterBucketsTests/
  LetterBucketsUITests/
  Generated/Content/                     # gitignored
  Generated/Packs/                       # gitignored
  Generated/Fixtures/                    # gitignored
docs/ios/
  app-store.md
  achievements.csv
  review-notes.txt
  account-checklist.md
```

---

### Task 0: Romanian Gemini voice completion

**Files:**

- Add: `scripts/generate_ro_words.mjs`, `scripts/verify_ro_words.py`, `scripts/build_tts_review.mjs`, `scripts/ro-words-daily.sh`, `scripts/tts-review.template.html`
- Modify: `messages/{en,it,ro,de,ru}.json` (Romanian voice attribution)
- Regen: `static/audio/words/ro/*.mp3`, `static/audio/p2/words/ro/*.mp3`, `static/audio/p3/words/ro/*.mp3`
- Test: `scripts/validate_assets.mjs` (existing)

**Interfaces:**

- Consumes: the existing untracked Gemini tooling in the main worktree.
- Produces: 450 Romanian clips, all from the Gemini voice; a reproducible, key-free tooling commit.

- [ ] **Step 1: Commit the tooling without keys**

Add the five scripts above, confirm none contains an API key, and commit:

```bash
git add scripts/generate_ro_words.mjs scripts/verify_ro_words.py scripts/build_tts_review.mjs scripts/ro-words-daily.sh scripts/tts-review.template.html
git commit -m "chore: add Romanian Gemini voice tooling"
```

- [ ] **Step 2: Finish the 374 distinct words**

Run `sh scripts/ro-words-daily.sh` until it reports `words on disk: 374 / 374` (about two runs at the Tier 1 limit). Each run generates, verifies and rebuilds the review page.

- [ ] **Step 3: Verify with ASR and regenerate weak clips**

Run `.venv-tts/bin/python scripts/verify_ro_words.py`. Every score must be at or above `0.6`; regenerate any weak word with `node --import tsx scripts/generate_ro_words.mjs --force` after removing its raw WAV, then re-verify.

- [ ] **Step 4: Human listening gate**

Run `node --import tsx scripts/build_tts_review.mjs --locale ro`, open `candidates/tts-review/index.html`, and have the user approve every flagged clip. Do not install clips before approval.

- [ ] **Step 5: Install all 450 clips**

Run `node scripts/install_ro_clips.mjs`. Confirm the installed set is exactly 450 files per the three packages (150 each), mono 24 kHz, 250 ms lead-in, 0.15–4 s, at most 20 KB each, and matched loudness. No MOSS clip may remain.

- [ ] **Step 6: Update the attribution**

Replace the Romanian voice copy in all five `messages/*.json` files: the voice is generated with Gemini TTS, not MOSS or a cloned reference. Keep the attribution for the other engines.

- [ ] **Step 7: Validate and commit**

Run `node scripts/validate_assets.mjs --packages` and `pnpm test`. Expected: PASS with 450 Romanian clips and no missing file.

```bash
git add static/audio messages
git commit -m "feat(ro): ship the Gemini voice for all Romanian words"
```

---

### Task 1: World 2–3 stickers and chapter names

**Files:**

- Regen: `static/art/p2/stickers/l01.webp` … `l50.webp`, `static/art/p3/stickers/l01.webp` … `l50.webp`
- Modify: `scripts/check_build_size.mjs`, `scripts/validate_assets.mjs`
- Create: `src/lib/content/chapters.ts`, `src/lib/content/chapters.test.ts`
- Modify: `scripts/export_content.ts`
- Test: `src/lib/content/chapters.test.ts`

**Interfaces:**

- Produces: `CHAPTER_NAMES: Record<PackageId, Record<Locale, string[]>>` with 15 chapters × 5 names; `chapters.json` in the web export.

- [ ] **Step 1: Write the failing chapter test**

```ts
import { CHAPTER_NAMES } from './chapters.ts';
test('every world has five non-empty chapter names in five languages', () => {
	for (const pkg of ['p1', 'p2', 'p3']) {
		for (const locale of ['en', 'it', 'ro', 'de', 'ru']) {
			expect(CHAPTER_NAMES[pkg][locale]).toHaveLength(5);
			expect(CHAPTER_NAMES[pkg][locale].every((name) => name.trim().length > 0)).toBe(true);
		}
	}
});
```

- [ ] **Step 2: Run it to verify it fails**

Run: `pnpm test src/lib/content/chapters.test.ts`
Expected: FAIL because `chapters.ts` does not exist.

- [ ] **Step 3: Add the chapter names**

World 1 keeps its existing names. Worlds 2–3 use:

- p2: Around the house, In the city, Machines, Wild places, Fairy tales.
- p3: Me and others, At the table, Festivals, Sky and earth, Stories and heroes.

Translate all ten into IT/RO/DE/RU. The web's `ChapterTabs` may keep its current labels; the native export uses this file. Export `chapters.json` from `scripts/export_content.ts`.

- [ ] **Step 4: Generate the 100 stickers**

Run:

```bash
pnpm content:export
../flux2-klein-mlx-studio/.venv/bin/python scripts/generate_stickers.py --package p2 --all
../flux2-klein-mlx-studio/.venv/bin/python scripts/generate_stickers.py --package p3 --all
```

Review both 50-item contact sheets, regenerate outliers with `--only <levels> --force`, and confirm no text or letters in any image.

- [ ] **Step 5: Extend the asset gates**

Add 50 P2 and 50 P3 sticker counts to `scripts/check_build_size.mjs` and `scripts/validate_assets.mjs`; the web build must fail if a sticker is missing.

- [ ] **Step 6: Run the gates**

Run: `pnpm test src/lib/content/chapters.test.ts && node scripts/validate_assets.mjs --packages && pnpm size`
Expected: PASS; 50 stickers per world, 150 total.

- [ ] **Step 7: Commit**

```bash
git add scripts src/lib/content static/art/p2/stickers static/art/p3/stickers
git commit -m "feat(content): complete world 2-3 stickers and chapter names"
```

---

### Task 2: iOS content export and puzzle fixtures

**Files:**

- Create: `scripts/build-ios-content.mjs`, `scripts/build-ios-content.test.mjs`
- Create: `scripts/build-puzzle-fixtures.mjs`
- Modify: `package.json` (`ios:content`, `ios:content:check`, `ios:fixtures`)
- Modify: `.gitignore` (`ios/Generated/`)
- Output: `ios/Generated/Content/content.json`, `ios/Generated/Content/{plates,clues,clips,stickers,audio}/…`, `ios/Generated/Fixtures/puzzles.json`

**Interfaces:**

- `node scripts/build-ios-content.mjs [--out <dir>] [--check]`
- `node scripts/build-puzzle-fixtures.mjs [--out <dir>] [--check]`
- Content JSON shape:

```json
{
	"version": 1,
	"locales": [
		{
			"language": "en",
			"worlds": [
				{
					"id": "p1",
					"chapters": [{ "id": 1, "name": "Home & Garden" }],
					"levels": [
						{
							"id": 1,
							"theme": "Pets",
							"plate": "plates/p1/l01.webp",
							"sticker": "stickers/p1/l01.webp",
							"words": [
								{
									"id": "p1-1-0",
									"word": "CAT",
									"spoken": null,
									"clue": "clues/en/p1/l01-w1.webp",
									"audio": { "default": "clips/en/default/p1/l01-w1.mp3" }
								}
							]
						}
					]
				}
			]
		}
	],
	"voices": [
		{ "id": "narratrice", "language": "it", "name": "Narratrice", "folder": "", "default": true }
	]
}
```

- Puzzle fixture shape: `{ "entries": [{ "language": "en", "level": 1, "wordIndex": 0, "word": "CAT", "gaps": [1], "decoys": [], "tiles": [{ "id": "t0", "letter": "A", "decoy": false }] }] }`.

- [ ] **Step 1: Write the failing export test**

Assert a fresh output contains 3 worlds × 50 levels × 3 words, 5 languages, 450 entries per language, 5 voices, 50 P1 plates, 750 P1 clues, 1,350 P1 clips, 50 P1 stickers, SFX and music; every clue/audio path exists; every audio map has the right voice keys; a missing source file exits non-zero; `--check` fails on a stale output.

- [ ] **Step 2: Run it to verify it fails**

Run: `node --test scripts/build-ios-content.test.mjs`
Expected: FAIL because the exporter does not exist.

- [ ] **Step 3: Implement the exporter**

Read `scripts/content*.json`, `scripts/themes*.json`, `scripts/voices.json` and `scripts/chapters.json`; build the slim content JSON; copy P1 assets into the output tree; validate counts, alphabets, unique words per level, chapter counts and missing files. Use `--check` to validate an existing output without rewriting.

- [ ] **Step 4: Implement the puzzle fixture exporter**

Import the web `buildPuzzle` and `createPuzzleState` from `src/lib/game/puzzle.ts` through `tsx`; write one entry per language/level/word with the exact gaps, decoys and tray order. `--check` must fail when the fixtures drift.

- [ ] **Step 5: Run the tests and the real export**

Run:

```bash
node --test scripts/build-ios-content.test.mjs
pnpm ios:content
pnpm ios:fixtures
```

Expected: PASS; output reports 450 entries per language, 50/750/1,350/50 P1 assets and 2,250 fixtures.

- [ ] **Step 6: Commit**

```bash
git add scripts/build-ios-content.mjs scripts/build-ios-content.test.mjs scripts/build-puzzle-fixtures.mjs package.json .gitignore
git commit -m "feat: export Letter Buckets content for the native app"
```

---

### Task 3: World 2–3 pack builder

**Files:**

- Create: `scripts/build-ios-packs.mjs`, `scripts/build-ios-packs.test.mjs`
- Modify: `package.json` (`ios:packs`, `ios:packs:check`)
- Output: `ios/Generated/Packs/v1/{p2,p3}/{locale}/{voice}/manifest.json` plus 400 files per pack

**Interfaces:**

- `node scripts/build-ios-packs.mjs [--out <dir>] [--check]`
- `manifest.json`: `{ version, world, language, voice, totalBytes, files: [{ path, bytes, sha256 }] }`.
- 18 packs; 400 files each; exact set: 50 plates, 150 clues, 150 clips, 50 stickers.

- [ ] **Step 1: Write the failing pack test**

Build one temp pack; assert 400 files, the exact per-type counts, every SHA-256 matches, `totalBytes` equals the sum, the manifest decodes with the Swift shape, a missing sticker fails, and a stale `--check` fails.

- [ ] **Step 2: Run it to verify it fails**

Run: `node --test scripts/build-ios-packs.test.mjs`
Expected: FAIL because the builder does not exist.

- [ ] **Step 3: Implement the builder**

Read `ios/Generated/Content/content.json`; for each world 2–3, locale and voice, copy the four asset groups and write the manifest with SHA-256 through `node:crypto`. Stage under `ios/Generated/Packs/v1/…`; never include world 1.

- [ ] **Step 4: Run the test and the real build**

Run: `node --test scripts/build-ios-packs.test.mjs && pnpm ios:packs`
Expected: PASS; 18 packs, 7,200 files, each pack about 1.9 MB.

- [ ] **Step 5: Deploy the packs**

Create the Cloudflare Pages project `letter-buckets-packs` once, then deploy the staging tree:

```bash
pnpm dlx wrangler@latest pages project create letter-buckets-packs --production-branch main --force
pnpm dlx wrangler@latest pages deploy ios/Generated/Packs --project-name letter-buckets-packs --branch main
```

Attach `packs.letter-buckets.aiu-media.com` to the project. Verify `https://packs.letter-buckets.aiu-media.com/v1/p2/en/default/manifest.json` returns 200 and one file from it downloads. Until the custom domain resolves, the app uses the project's `pages.dev` host and the final URL is recorded in `ios/README.md`.

- [ ] **Step 6: Commit**

```bash
git add scripts/build-ios-packs.mjs scripts/build-ios-packs.test.mjs package.json
git commit -m "feat: build checksummed world 2-3 asset packs"
```

---

### Task 4: XcodeGen scaffold, app shell and design tokens

**Files:**

- Create: `ios/project.yml`, `ios/LetterBuckets/App/LetterBucketsApp.swift`, `ios/LetterBuckets/App/AppRoute.swift`, `ios/LetterBuckets/Design/Theme.swift`, `ios/LetterBuckets/Resources/Info.plist`, `ios/LetterBuckets/Resources/PrivacyInfo.xcprivacy`, `ios/LetterBuckets/Resources/Assets.xcassets/Contents.json`, `ios/LetterBucketsUITests/LaunchTests.swift`
- Modify: `.gitignore` (Xcode user data)

**Interfaces:**

- Xcode target `LetterBuckets`; test targets `LetterBucketsTests`, `LetterBucketsUITests`.
- `Theme.paper`, `paperDeep`, `ink`, `inkSoft`, `sage`, `ochre`, `berry`, `gold`, `cream`, `cork`; `Font.nunito(_ size: CGFloat, weight:)`.
- `AppRoute { home, levelMap, level(world: WorldID, level: Int), wordBook, album, progress, settings }`.

- [ ] **Step 1: Write the failing launch UI test**

Launch the app; assert the home shows `Letter Buckets`, a Play button with accessibility id `home.play`, and a settings button `home.settings`; assert portrait.

- [ ] **Step 2: Run it to verify it fails**

Run:

```bash
cd ios && xcodegen generate && xcodebuild test -project LetterBuckets.xcodeproj -scheme LetterBuckets -destination 'platform=iOS Simulator,name=iPhone 16 Pro,OS=18.5' -only-testing:LetterBucketsUITests/LaunchTests
```

Expected: FAIL because the project and test do not exist.

- [ ] **Step 3: Create the XcodeGen project**

Use iOS 17.0, `SWIFT_VERSION 5.0`, `SWIFT_STRICT_CONCURRENCY minimal`, `GENERATE_INFOPLIST_FILE NO`, bundle `com.aiu-media.letterbuckets.ios`, team `V3YLAFRD23`, `TARGETED_DEVICE_FAMILY 1,2`, iPhone portrait and iPad all orientations, `CODE_SIGNING_ALLOWED=NO` in Debug, automatic signing in Release. Add `Generated/Content` as a folder reference, `PrivacyInfo.xcprivacy`, `Assets.xcassets`, and a `LetterBuckets.entitlements` with Game Center.

- [ ] **Step 4: Add the design tokens and minimal home**

Port the web palette and spacing; add a rounded Nunito helper with a system fallback. The home shows the brand, a Play placeholder and Settings; Play sets `AppRoute.levelMap`, Settings sets `AppRoute.settings`.

- [ ] **Step 5: Run the launch test**

Run the command from Step 2. Expected: PASS.

- [ ] **Step 6: Commit**

```bash
git add ios .gitignore
git commit -m "feat: scaffold the native Letter Buckets app"
```

---

### Task 5: Content model, bundle loader and failure surface

**Files:**

- Create: `ios/LetterBuckets/Model/AppLanguage.swift`, `Model/WorldID.swift`, `Model/ContentBundle.swift`, `Content/ContentLoader.swift`, `UI/Components/ContentErrorView.swift`
- Create: `ios/LetterBucketsTests/ContentBundleTests.swift`
- Modify: `ios/LetterBuckets/App/LetterBucketsApp.swift`

**Interfaces:**

- `enum AppLanguage: String, CaseIterable, Codable, Identifiable { case en, it, ro, de, ru }` with `nativeName`, `systemDefault()`.
- `enum WorldID: String, CaseIterable, Codable, Identifiable { case p1, p2, p3 }` with `number`, `next`, `assetFolder`.
- `struct ContentBundle { let version: Int; let locales: [LocaleContent]; let voices: [Voice]; func locale(_:); func world(_:language:); func level(world:language:level:); func chapterName(world:language:chapter:); func voices(for:) }`.
- `struct LocaleContent { let language: AppLanguage; let worlds: [WorldContent] }`; `WorldContent { id, chapters, levels }`; `ChapterContent { id, name }`; `LevelContent { id, theme, plate, sticker, words }`; `WordContent { id, word, spoken, clue, audio }`; `Voice { id, language, name, folder, isDefault }`.
- `ContentLoader.load(bundle:) throws -> ContentBundle`, `ContentError.message`.
- Paths: P1 assets resolve from `Bundle.main/Content/…`; world 2–3 assets resolve through the download store.

- [ ] **Step 1: Write the failing content tests**

Assert 3 worlds, 50 levels each, 3 words each, 5 languages, 450 entries per language, 5 voices, unique words within a level, uppercase 3–8 letters over the locale alphabet, 5 chapter names per world/language, every P1 clue/clip/plate/sticker path exists, world 2–3 content exists even without assets, and a missing `content.json` produces a readable `ContentError`.

- [ ] **Step 2: Run them to verify they fail**

Run: `xcodebuild test ... -only-testing:LetterBucketsTests/ContentBundleTests`
Expected: FAIL because the types and loader do not exist.

- [ ] **Step 3: Implement the Codable model and loader**

Decode the generated JSON; index worlds/levels by id; resolve P1 asset URLs; expose a `ContentErrorView` with “Content unavailable” and the detail only in Debug. The app catches the error at launch and never crashes.

- [ ] **Step 4: Run the tests**

Run the command from Step 2. Expected: PASS.

- [ ] **Step 5: Commit**

```bash
git add ios/LetterBuckets ios/LetterBucketsTests
git commit -m "feat: load the native Letter Buckets content"
```

---

### Task 6: Puzzle engine and web parity fixtures

**Files:**

- Create: `ios/LetterBuckets/Model/Puzzle.swift`, `Model/Random.swift`
- Create: `ios/LetterBucketsTests/PuzzleTests.swift`

**Interfaces:**

- `struct PuzzleSpec: Equatable { let level: Int; let wordIndex: Int; let word: String; let gaps: [Int]; let decoys: [String] }`.
- `struct Tile: Equatable, Identifiable { let id: String; let letter: String; let isDecoy: Bool }`.
- `struct PuzzleState: Equatable { let spec: PuzzleSpec; var placed: [Int: String]; var remaining: [Tile]; var isComplete: Bool }`.
- `enum PlaceOutcome: Equatable { case placed, wrong, wrongWord(suggestedSlot: Int) }`.
- `enum PuzzleEngine { static func build(level:wordIndex:word:language:) -> PuzzleSpec; static func state(for:) -> PuzzleState; static func place(_:tileID:slot:) -> (PuzzleState, PlaceOutcome); static func hintTarget(_:) -> (slot: Int, tileID: String)?; static func gapCount(for:) -> Int; static func minWordLength(for:) -> Int }`.
- `enum Random { static func fnv1a32(_:); struct Mulberry32 { init(seed: UInt32); mutating func next() -> UInt32; mutating func double() -> Double } }`.

- [ ] **Step 1: Write the failing parity test**

Decode `ios/Generated/Fixtures/puzzles.json`; for every entry assert `PuzzleEngine.build(...).gaps == entry.gaps`, `.decoys == entry.decoys`, and `PuzzleEngine.state(for: spec).remaining.map { [$0.id, $0.letter, $0.isDecoy] }` equals the fixture tiles. Add assertions: at least two revealed letters; no gap duplicates; every decoy is absent from the word; the same input is deterministic.

- [ ] **Step 2: Run it to verify it fails**

Run: `xcodebuild test ... -only-testing:LetterBucketsTests/PuzzleTests`
Expected: FAIL because the engine does not exist.

- [ ] **Step 3: Implement the engine exactly**

Port the web algorithm: FNV-1a 32-bit hash, `mulberry32`, seeded Fisher–Yates, gap counts `1,1,1,1,2,2,2,3,3,4`, minimum word length `gaps + 2`, per-locale confusable maps and fallback alphabet, decoys 0/1/2 by level band, tile ids `t0…`, tray order from `tiles:level:wordIndex:word`. Implement placement, wrong-word suggested slot, hint target and completion.

- [ ] **Step 4: Run the tests**

Run the command from Step 2. Expected: PASS for all 2,250 fixture entries.

- [ ] **Step 5: Commit**

```bash
git add ios/LetterBuckets/Model ios/LetterBucketsTests/PuzzleTests.swift
git commit -m "feat: mirror the web puzzle engine"
```

---

### Task 7: Session, progress, save and attempt evidence

**Files:**

- Create: `ios/LetterBuckets/Model/LevelSession.swift`, `Model/ProgressStore.swift`, `Model/SaveData.swift`, `Model/Metrics.swift`
- Create: `ios/LetterBucketsTests/SessionTests.swift`, `ProgressStoreTests.swift`

**Interfaces:**

- `struct SaveData: Codable, Equatable { var version: Int; var settings: Settings; var locales: [String: LocaleProgress] }`.
- `struct Settings { language, mode, muted, volumes, activeWorld, voice, coachDone }`.
- `struct LocaleProgress { worlds: [String: WorldProgress] }`; `WorldProgress { clearedThrough, levelWords, unlocked, chapterStamps, cleanLevels, noHelpLevels, hintUsage, wordMistakes, hintedLevels, metrics }`.
- `@MainActor final class LevelSession { openBucket, closeWord, place, requestHint, noteInteraction, pauseHints, resumeHints, reset; var onWordComplete, onLevelComplete, onAttempt, onHintUsed; var hintInterval: TimeInterval }`.
- `@MainActor final class ProgressStore: ObservableObject { load, save, currentLevel, isLevelOpen, isWorldUnlocked, markWordComplete, markLevelComplete, recordAttempt, spendHint, reset, stickerLevels, badges, newlyEarnedBadges }`.

- [ ] **Step 1: Write the failing session tests**

Assert three buckets; completing a word fires once and marks the bucket done; reopening a done bucket shows the solved word; a wrong placement increments the word mistake count; closing and reopening the panel keeps the mistake; backgrounding and foregrounding keeps it; a manual hint sets `hintedThisLevel` for the rest of the level even after re-entry; `reset` clears the level evidence but not the world progress.

- [ ] **Step 2: Write the failing progress tests**

Use a temporary `UserDefaults` suite. Assert defaults; current level `clearedThrough + 1`; world unlock order; per-world/per-language isolation; stamps at 10/20/30/40/50; a first-try level is recorded only when all three words are first-try; a no-help level only when no manual hint was used; Play again clears the level words and evidence but keeps unlocked/stamps/marks; reset clears the active language across worlds and keeps settings; corrupt JSON falls back per locale without crashing; writes clamp bad values.

- [ ] **Step 3: Run them to verify they fail**

Run: `xcodebuild test ... -only-testing:LetterBucketsTests/SessionTests -only-testing:LetterBucketsTests/ProgressStoreTests`
Expected: FAIL.

- [ ] **Step 4: Implement the session and store**

Use a `Task`-based 10-second hint chain with an injectable `hintInterval`; auto-place once per interaction; auto hints never spend the manual budget. Persist attempt evidence in the save so re-entry and backgrounding cannot launder it. Record metrics only on the first permanent completion of a `level:word` key. Use `UserDefaults` key `letter-buckets.ios.save.v1`.

- [ ] **Step 5: Run the tests**

Run the command from Step 3. Expected: PASS.

- [ ] **Step 6: Commit**

```bash
git add ios/LetterBuckets/Model ios/LetterBucketsTests
git commit -m "feat: persist native sessions and progress"
```

---

### Task 8: Native audio engine

**Files:**

- Create: `ios/LetterBuckets/Audio/AudioEngine.swift`, `Audio/AVAudioOutput.swift`, `Audio/AudioSession.swift`
- Create: `ios/LetterBucketsTests/AudioEngineTests.swift`

**Interfaces:**

- `struct Volumes: Codable, Equatable { music, voice, sfx }`.
- `@MainActor protocol AudioOutput: AnyObject { activate(); playMusic(); stopMusic(); playVoice(url: URL); playSFX(_ name: String); setVolumes(_:); setVoiceEnabled(_:); handleBackground(); handleForeground() }`.
- `@MainActor final class AudioEngine: ObservableObject { init(output: AudioOutput); playVoice(language:voice:word:); playSFX(_:); startMusic(); stopMusic(); setMuted(_:); setVolumes(_:); handleScenePhase(_:) }`.

- [ ] **Step 1: Write the failing audio tests**

Use a spy output. Assert music starts once and not when muted; voice is optional; voice ducks and restores music; SFX respects its toggle and never overlaps a voice; volume changes reach the output; background pauses music and foreground resumes only if it was playing; a missing clip is a no-op.

- [ ] **Step 2: Run it to verify it fails**

Run: `xcodebuild test ... -only-testing:LetterBucketsTests/AudioEngineTests`
Expected: FAIL.

- [ ] **Step 3: Implement `AudioEngine` and `AVAudioOutput`**

Use `AVAudioSession` category `.playback`, mode `.default`, activated on first interaction. One looping music player, one voice player and a four-player SFX pool. Handle interruption and route-change notifications; use explicit ducking and restore; stop overlapping voice/SFX. Use the existing MP3s; never synthesize voice.

- [ ] **Step 4: Run the tests**

Run the command from Step 2. Expected: PASS.

- [ ] **Step 5: Commit**

```bash
git add ios/LetterBuckets/Audio ios/LetterBucketsTests/AudioEngineTests.swift
git commit -m "feat: add native audio playback"
```

---

### Task 9: Pack download manager

**Files:**

- Create: `ios/LetterBuckets/Downloads/PackManifest.swift`, `Downloads/PackClient.swift`, `Downloads/PackStore.swift`, `Downloads/DownloadManager.swift`
- Create: `ios/LetterBucketsTests/DownloadManagerTests.swift`

**Interfaces:**

- `struct PackManifest: Codable, Equatable { version, world, language, voice, files: [PackFile], totalBytes }`; `PackFile { path, bytes, sha256 }`.
- `enum PackStatus: Equatable { case missing, downloading(progress: Double), ready, failed(message: String) }`.
- `protocol PackClient { func manifest(world:language:voice:) async throws -> PackManifest; func file(path:) async throws -> Data }`.
- `struct PackConfig { let baseURL: URL; let expectedVersion: Int }`; the app passes `content.version`.
- `@MainActor final class DownloadManager: ObservableObject { init(config: PackConfig, client: PackClient); status(world:language:voice:), ensurePack(world:language:voice:), downloadAllWorlds(language:voice:), isReady(world:language:voice:), localURL(for:world:language:voice:) }`.
- Storage: `Application Support/Worlds/v1/{world}/{locale}/{voice}/`; excluded from backup.

- [ ] **Step 1: Write the failing download tests**

Use a mock client. Assert: a fresh world is `missing`; progress reaches 100%; a checksum mismatch deletes the file, sets `failed` and retries cleanly; a 404/offline sets a readable failure; a completed pack is `ready`; switching language/voice requires that pack; `downloadAllWorlds` fetches only worlds 2 and 3; a pack version mismatch fails; a partial pack is never `ready`.

- [ ] **Step 2: Run it to verify it fails**

Run: `xcodebuild test ... -only-testing:LetterBucketsTests/DownloadManagerTests`
Expected: FAIL.

- [ ] **Step 3: Implement the manifest, client and store**

Fetch `manifest.json` from `PackConfig.baseURL`, decode it, reject a manifest whose `version` does not equal `PackConfig.expectedVersion`, download each file with a six-request cap, verify SHA-256 via CryptoKit, write atomically into the pack folder, and update progress after each file. Persist the status separately from the save; clear a failed partial on retry.

- [ ] **Step 4: Run the tests**

Run the command from Step 2. Expected: PASS.

- [ ] **Step 5: Commit**

```bash
git add ios/LetterBuckets/Downloads ios/LetterBucketsTests/DownloadManagerTests.swift
git commit -m "feat: download and verify world 2-3 packs"
```

---

### Task 10: App model, home, world switch and download card

**Files:**

- Create: `ios/LetterBuckets/App/AppModel.swift`, `UI/Home/HomeView.swift`, `UI/Home/WorldSwitcher.swift`, `UI/Home/CoverView.swift`, `UI/Home/ShelfView.swift`, `UI/Components/DownloadCard.swift`
- Create: `ios/LetterBucketsUITests/HomeFlowTests.swift`
- Modify: `ios/LetterBuckets/App/LetterBucketsApp.swift`

**Interfaces:**

- `@MainActor final class AppModel: ObservableObject` with `content`, `progress`, `audio`, `downloads`, `gameCenter`, `route`, `activeWorld`, `session`, `wordPanel`, `levelComplete`; `play()`, `openWorld(_:)`, `openLevel(_:)`, `openSettings()`, `setLanguage(_:)`, `setNarrator(_:)`, `setMode(_:)`, `resetProgress()`, `ensureWorldReady(_:)`.
- Home accessibility ids: `home.play`, `home.world.p1`, `home.world.p2`, `home.world.p3`, `home.levels`, `home.words`, `home.album`, `home.progress`, `home.settings`, `home.language`, `home.download`.

- [ ] **Step 1: Write the failing home UI test**

Launch with a clean save; assert `letter Buckets`, Play with level 1 and the current theme, the three world buttons, locked world 2/3, and the four shelf destinations. Tap Play and assert the level map; tap Settings and assert the settings screen.

- [ ] **Step 2: Run it to verify it fails**

Run: `xcodebuild test ... -only-testing:LetterBucketsUITests/HomeFlowTests`
Expected: FAIL.

- [ ] **Step 3: Implement `AppModel` and the home**

Wire content, progress, audio, downloads and Game Center; route between home/map/level/book/album/progress/settings. The home reproduces the web cover with three fanned clue images for the current level, the bucket mascot, Play, world switcher, chapter stars, mode chip and shelf. Use large tap targets and VoiceOver labels.

- [ ] **Step 4: Add the download card and the readiness gate**

`openWorld(_:)` must route a world that is unlocked but not ready to the preparation card, never to its level map. Show a card when a world is downloading or ready, with world name, progress, percentage, retry and the “Download all worlds” shortcut for the grown-ups area. World 1 is always ready and never shows a download card.

- [ ] **Step 5: Run the home test**

Run the command from Step 2. Expected: PASS.

- [ ] **Step 6: Commit**

```bash
git add ios/LetterBuckets/App ios/LetterBuckets/UI ios/LetterBucketsUITests/HomeFlowTests.swift
git commit -m "feat: add the native home and world switch"
```

---

### Task 11: Level map, level screen and buckets

**Files:**

- Create: `ios/LetterBuckets/UI/LevelMap/LevelMapView.swift`, `ChapterTabs.swift`, `LevelGrid.swift`, `UI/Level/LevelView.swift`, `BucketView.swift`, `UI/Components/ToastView.swift`
- Create: `ios/LetterBucketsUITests/LevelMapTests.swift`

**Interfaces:**

- Level map ids: `map.chapter.1…5`, `map.level.1…50`, `map.back`.
- Level ids: `level.back`, `level.bucket.0…2`, `level.mute`, `level.playAgain`, `level.doneCount`.
- Locked level tap shows the localized “Finish level {n} first” toast; never navigates.

- [ ] **Step 1: Write the failing map/level UI test**

Open the map; assert five chapter tabs and ten levels in the active chapter; tap a locked level and assert the toast; tap level 1 and assert the level screen with three buckets, the plate, the theme and the done count.

- [ ] **Step 2: Run it to verify it fails**

Run: `xcodebuild test ... -only-testing:LetterBucketsUITests/LevelMapTests`
Expected: FAIL.

- [ ] **Step 3: Implement the level map**

Five chapter tabs with the localized names and stamp state; a 2×5 grid with done/current/locked states and a non-color cue; the current chapter selected by default; a back action to home. A world that is not ready never reaches this screen: the map is guarded by `downloads.isReady(world:language:voice:)` and the preparation card from Task 10.

- [ ] **Step 4: Implement the level screen and buckets**

Header with back, level number, theme, done count and mute; the 16:9 plate; three bucket buttons with clue images and closed/open/done states; “Play again” when all three are done. Tapping a bucket opens the word panel through `AppModel`.

- [ ] **Step 5: Run the test**

Run the command from Step 2. Expected: PASS.

- [ ] **Step 6: Commit**

```bash
git add ios/LetterBuckets/UI ios/LetterBucketsUITests/LevelMapTests.swift
git commit -m "feat: add the level map and bucket screen"
```

---

### Task 12: Word panel, tap/drag, hints and coach marks

**Files:**

- Create: `ios/LetterBuckets/UI/WordPanel/WordPanelView.swift`, `LetterTileView.swift`, `SlotView.swift`, `TrayView.swift`, `UI/Coach/CoachMarkView.swift`
- Create: `ios/LetterBucketsUITests/WordPanelTests.swift`

**Interfaces:**

- Panel ids: `wordPanel`, `wordPanel.close`, `wordPanel.hint`, `wordPanel.hear`, `wordPanel.word.<n>`, `wordPanel.slot.<n>`, `wordPanel.tile.<id>`, `wordPanel.done`, `coach`.
- Tap path: select a tile, then a slot. Drag path: drag a tile onto a slot; a 6-point threshold starts the drag; a ghost follows the finger.
- Hint chain: 10 s pulse slot → 10 s pulse tile → auto-place; one auto-place per interaction; manual hint spends one budget unit.

- [ ] **Step 1: Write the failing panel UI test**

Open a bucket; assert the clue, word row, tray and hint button. Tap a tile then the correct slot and assert the letter is placed. Drag a tile to the wrong slot and assert it returns and the word is unchanged. Tap the hint button and assert a slot pulses. Close and reopen; assert the word resets but a manual hint is remembered for the level evidence.

- [ ] **Step 2: Run it to verify it fails**

Run: `xcodebuild test ... -only-testing:LetterBucketsUITests/WordPanelTests`
Expected: FAIL.

- [ ] **Step 3: Implement the panel and both input paths**

Use a `ZStack` with the word row, tray and a drag layer. Track tile and slot frames; on drop, call `LevelSession.place`; animate correct snap, wrong bounce and wrong-word pulse. Keep the tray tiles at least 44 pt; the word row must fit 8 letters on a 320 pt screen.

- [ ] **Step 4: Implement hints and coach marks**

Use the session's `hintInterval` (10 s production, short in UI tests). Pulse the slot/tile, auto-place once, and stop until the next interaction. The lightbulb advances immediately and shows the budget count; when the budget is zero, disable it. Show coach step 1 on level 1 and step 2 in the panel; “How to play” resets the flag.

- [ ] **Step 5: Add accessibility**

Buckets: “Bucket 1, closed”, “Bucket 2, open”, “Bucket 3, done”. Tiles: “Letter A”. Slots: “Empty slot 2 of 4” or “Letter C”. Announce placements and completions politely. Trap focus in the panel and restore it to the bucket on close.

- [ ] **Step 6: Run the test**

Run the command from Step 2. Expected: PASS.

- [ ] **Step 7: Commit**

```bash
git add ios/LetterBuckets/UI ios/LetterBucketsUITests/WordPanelTests.swift
git commit -m "feat: add tap and drag word play with hints"
```

---

### Task 13: Completion, stamps, stickers, badges and Next

**Files:**

- Create: `ios/LetterBuckets/UI/Completion/LevelCompleteView.swift`, `WordCompleteCard.swift`, `StickerView.swift`, `BadgeRow.swift`, `CelebrationView.swift`
- Create: `ios/LetterBucketsUITests/CompletionTests.swift`
- Modify: `ios/LetterBuckets/App/AppModel.swift`

**Interfaces:**

- On the third word: mark the level complete, persist words/stamps/stickers/marks/metrics, submit achievements, play the level cue, show the overlay after the panel closes.
- `nextAction`: next level in the world; at level 50, the next world when ready, or its preparation card; at world 3 level 50, the Word Book.
- Overlay ids: `complete.next`, `complete.back`, `complete.words`, `complete.sticker`, `complete.badges`.

- [ ] **Step 1: Write the failing completion UI test**

Complete the three words of level 1 with the test hint interval; assert the overlay, the three words with speakers, the sticker and the Next action. Tap Next and assert level 2. Clear level 10 and assert the chapter stamp; assert a new first-try badge when all three words are clean.

- [ ] **Step 2: Run it to verify it fails**

Run: `xcodebuild test ... -only-testing:LetterBucketsUITests/CompletionTests`
Expected: FAIL.

- [ ] **Step 3: Implement completion and the overlay**

Persist word completions as they happen; play `word-complete` when a word is finished; on the third word, mark the level, stamp at 10/20/30/40/50, sticker, first-try/no-help marks and badges, and play `level-complete`. Show confetti unless Reduce Motion; a stamp animation; the three words with speakers; the correct primary action.

- [ ] **Step 4: Implement the world transition**

At level 50, if the next world is ready, Next opens its level 1; if not, the primary action opens the preparation card and starts the download. At world 3 level 50, show the final celebration and the Word Book.

- [ ] **Step 5: Run the test**

Run the command from Step 2. Expected: PASS.

- [ ] **Step 6: Commit**

```bash
git add ios/LetterBuckets/UI ios/LetterBuckets/App ios/LetterBucketsUITests/CompletionTests.swift
git commit -m "feat: complete levels and celebrate"
```

---

### Task 14: Word Book, album and progress

**Files:**

- Create: `ios/LetterBuckets/UI/WordBook/WordBookView.swift`, `WordChip.swift`, `UI/Album/AlbumView.swift`, `AlbumSpread.swift`, `StickerSlot.swift`, `UI/Progress/ProgressView.swift`, `MetricCard.swift`
- Create: `ios/LetterBucketsUITests/CollectionTests.swift`

**Interfaces:**

- Word Book: per-world count `{done} of 150 words` for the active world and language; five chapters; 50 levels × 3 chips; unlocked chip with clue, word and speaker; locked chip with “?”; the home world switch selects the world.
- Album: world chip, `{done} of 50 stickers`, five spreads, ten stickers, four badge rows, dot pager; a filled sticker opens its level.
- Progress: words completed, first try, with mistakes, correct/wrong letters, accuracy; per-chapter cards; empty state.

- [ ] **Step 1: Write the failing collection UI test**

Open Word Book, assert the count and a locked chip; complete a word and assert its chip is unlocked and speaks. Open Album, assert 50 sticker slots and the four badge rows; open Progress and assert the summary cards.

- [ ] **Step 2: Run it to verify it fails**

Run: `xcodebuild test ... -only-testing:LetterBucketsUITests/CollectionTests`
Expected: FAIL.

- [ ] **Step 3: Implement the three screens**

Use the world/language progress; compute the counts and badge states; play word clips from chips; open a filled sticker's level; show the empty state when no words are complete.

- [ ] **Step 4: Run the test**

Run the command from Step 2. Expected: PASS.

- [ ] **Step 5: Commit**

```bash
git add ios/LetterBuckets/UI ios/LetterBucketsUITests/CollectionTests.swift
git commit -m "feat: add Word Book, album and progress"
```

---

### Task 15: Settings, downloads UI and reset

**Files:**

- Create: `ios/LetterBuckets/UI/Settings/SettingsView.swift`, `DownloadWorldsView.swift`, `LanguagePicker.swift`, `NarratorPicker.swift`, `ModePicker.swift`, `VolumeSlider.swift`, `ResetHoldButton.swift`, `AboutView.swift`, `LicensesView.swift`, `GameCenterRow.swift`
- Create: `ios/LetterBucketsUITests/SettingsTests.swift`

**Interfaces:**

- Rows: language (5 native names), narrator (Italian only, 5 rows with preview), mode (3 cards), music/voice/SFX toggles and sliders, Download all worlds, Game Center status, reset (3-second hold), How to play, About, licenses.
- Grown-ups area has no external link; About and licenses are in-app text.

- [ ] **Step 1: Write the failing settings UI test**

Open Settings; switch to Italiano and assert the home copy; switch the narrator and assert the preview; change the mode; move a slider; open Download all worlds and assert world 2/3 progress; press and hold reset for 3 s and confirm progress clears while language/audio remain; assert the Game Center row.

- [ ] **Step 2: Run it to verify it fails**

Run: `xcodebuild test ... -only-testing:LetterBucketsUITests/SettingsTests`
Expected: FAIL.

- [ ] **Step 3: Implement settings**

Bind to `ProgressStore` and `AudioEngine`; apply language/narrator/mode immediately; persist. Reset is a hold gesture with a visible progress ring; it clears the active language across worlds and keeps settings. Download all worlds calls `DownloadManager.downloadAllWorlds` for the active language/narrator and shows progress/retry/offline.

- [ ] **Step 4: Implement About and licenses**

Port the web About copy, the AIU Media note, the Nunito OFL attribution, the art/TTS/music attributions, and the Romanian Gemini voice note. No external links.

- [ ] **Step 5: Run the test**

Run the command from Step 2. Expected: PASS.

- [ ] **Step 6: Commit**

```bash
git add ios/LetterBuckets/UI ios/LetterBucketsUITests/SettingsTests.swift
git commit -m "feat: add settings, downloads and reset"
```

---

### Task 16: Game Center achievements

**Files:**

- Create: `ios/LetterBuckets/GameCenter/AchievementCatalog.swift`, `GameCenterClient.swift`, `GameCenterService.swift`, `ios/LetterBuckets/LetterBuckets.entitlements`
- Create: `ios/LetterBucketsTests/AchievementTests.swift`, `GameCenterServiceTests.swift`
- Create: `docs/ios/achievements.csv`, `ios/AppStore/achievements/*.png`

**Interfaces:**

- `struct Achievement { id, titleKey, descriptionKey, points, imageName }`.
- `AchievementCatalog.all`: 23 ids; `chapter(world:chapter:)`, `world(_:)`, `milestones(levelsCleared:wordsCompleted:)`.
- `protocol GameCenterClient { authenticate() async -> Bool; report(_ ids: [String]) async; presentAchievements() async }`.
- `@MainActor final class GameCenterService: ObservableObject { isAuthenticated, authenticate(), report(progress:), present() }`.
- Thresholds: 10, 50, 100, 150 levels; 450 words; chapter 1–5 per world; world completion.
- Idempotent reporting; unauthenticated/failing client never blocks.

- [ ] **Step 1: Write the failing achievement tests**

Assert 23 unique ids; 15 chapter ids; 3 world ids; 5 milestone ids; the exact point table; thresholds fire once at 10/50/100/150 and 450; duplicate reports are idempotent; best single-language progress is used; an unauthenticated or throwing client never throws.

- [ ] **Step 2: Run them to verify they fail**

Run: `xcodebuild test ... -only-testing:LetterBucketsTests/AchievementTests -only-testing:LetterBucketsTests/GameCenterServiceTests`
Expected: FAIL.

- [ ] **Step 3: Implement the catalog and service**

Create the 23 ids and point table; authenticate silently at launch without presenting the sign-in view; report after word/level completion; keep local progress authoritative. Add the Game Center entitlement.

- [ ] **Step 4: Generate the achievement packet**

Write `docs/ios/achievements.csv` with id, title, description, points and image. Render 23 512×512 PNGs: chapter emblems for chapters, world stickers for worlds, bucket/star milestones for milestones. Localize titles/descriptions in the string catalog (Task 17).

- [ ] **Step 5: Run the tests**

Run the command from Step 2. Expected: PASS.

- [ ] **Step 6: Commit**

```bash
git add ios/LetterBuckets/GameCenter ios/LetterBuckets/LetterBuckets.entitlements ios/LetterBucketsTests docs/ios/achievements.csv ios/AppStore/achievements
git commit -m "feat: add Game Center achievements"
```

---

### Task 17: Resources, localization and accessibility

**Files:**

- Create: `ios/LetterBuckets/Resources/Fonts/Nunito-Regular.ttf`, `Nunito-SemiBold.ttf`, `Nunito-Bold.ttf`, `Nunito-ExtraBold.ttf`
- Create: `ios/LetterBuckets/Resources/Assets.xcassets/AppIcon.appiconset/*`, `LaunchBackground.colorset/*`
- Create: `ios/LetterBuckets/Resources/Localizable.xcstrings`
- Modify: `ios/LetterBuckets/Resources/Info.plist`, `PrivacyInfo.xcprivacy`, `Design/Theme.swift`
- Create: `ios/LetterBucketsTests/ResourceTests.swift`

**Interfaces:**

- Font helper resolves `Nunito-Bold` etc., falls back to `.rounded`.
- String catalog keys: existing web keys plus `world`, `world1…3`, `download*`, `downloadAllWorlds`, `preparingWorld`, `retry`, `offline`, `gameCenter`, `achievements`, `chapterP2_1…5`, `chapterP3_1…5`, `achievement*`, `about`, `licenses`.
- All five languages non-empty; no key falls back to the key name in the UI.

- [ ] **Step 1: Write the failing resource tests**

Assert `UIFont(name: "Nunito-Bold", size: 16)` is non-nil; every catalog key exists in EN/IT/RO/DE/RU with a non-empty value; the app icon has a 1024×1024 no-alpha image; the privacy manifest declares no tracking, no collected data and the `UserDefaults` reason; the launch color exists.

- [ ] **Step 2: Run them to verify they fail**

Run: `xcodebuild test ... -only-testing:LetterBucketsTests/ResourceTests`
Expected: FAIL.

- [ ] **Step 3: Add the fonts, icon, launch and privacy**

Download the four Nunito TTFs under the OFL, register `UIAppFonts`, generate the 1024 icon from the web bucket icon without alpha, set the paper launch background, and write the privacy manifest with no tracking, no collected data, and `NSPrivacyAccessedAPICategoryUserDefaults` reason `CA92.1`. Set light appearance only.

- [ ] **Step 4: Add the string catalog**

Port the 108 web keys and add the native keys; translate chapter names, achievement titles/descriptions and download/Game Center copy into all five languages. The user reviews Romanian, German and Russian copy before submission.

- [ ] **Step 5: Add accessibility and Dynamic Type**

Map the web labels to VoiceOver labels, traits and hints; make labels scale; keep tiles stable; add Reduce Motion alternatives; verify 44 pt targets and 8-letter words on a 320 pt screen; verify Romanian/German/Russian glyphs.

- [ ] **Step 6: Run the tests**

Run the command from Step 2. Expected: PASS.

- [ ] **Step 7: Commit**

```bash
git add ios/LetterBuckets/Resources ios/LetterBuckets/Design ios/LetterBucketsTests/ResourceTests.swift
git commit -m "feat: add native resources and five-language localization"
```

---

### Task 18: Screenshots, App Store metadata, archive and checklist

**Files:**

- Create: `ios/LetterBucketsUITests/ScreenshotTests.swift`
- Create: `ios/AppStore/metadata/{en-US,it,ro,de-DE,ru}/…`
- Create: `ios/scripts/archive.sh`, `ios/scripts/validate-metadata.py`, `ios/scripts/upload.md`, `ios/ExportOptions.plist`, `ios/README.md`
- Create: `docs/ios/app-store.md`, `docs/ios/review-notes.txt`, `docs/ios/account-checklist.md`
- Modify: `ios/project.yml` (version/build settings if needed)

**Interfaces:**

- Screenshots: home, level map, word panel, level complete, album/settings; 6.9-inch (1320×2868) and 6.5-inch (1242×2688); EN/IT/RO/DE/RU.
- Metadata limits: name 30, subtitle 30, keywords 100, promotional text 170, description 4000, release notes 4000; three to five description paragraphs; https URLs; brand name untranslated.
- `archive.sh` reads `TEAM_ID` (default `V3YLAFRD23`), `BUNDLE_ID` (default `com.aiu-media.letterbuckets.ios`), `SCHEME` (default `LetterBuckets`), supports `--dry-run` and `--build-number`.

- [ ] **Step 1: Write the failing screenshot test**

Capture the five screens at 6.9-inch and 6.5-inch in each app language; assert the files exist, have the expected dimensions, and contain no system status bar artifacts.

- [ ] **Step 2: Run it to verify it fails**

Run: `xcodebuild test ... -only-testing:LetterBucketsUITests/ScreenshotTests`
Expected: FAIL.

- [ ] **Step 3: Implement the screenshot capture**

Use launch arguments for language and a seeded save; navigate to each screen; save PNGs under `ios/AppStore/screenshots/{locale}/{size}/`. Keep the app UI only; no device frames.

- [ ] **Step 4: Write the metadata and validator**

Write the five store listings with the agreed price/category/age, privacy/support URLs, keywords and review notes. The validator enforces the hard limits, paragraph count, https URLs and the untranslated brand. Separately update `https://aiu-media.com/en/privacy` with an app section that mentions the optional world 2–3 download and Cloudflare; that site lives outside this repo and is a human step.

- [ ] **Step 5: Write the archive and upload packet**

Archive Release with automatic signing; export an App Store IPA to `ios/build/export/LetterBuckets.ipa`; document the App Store Connect API key path and altool upload. Write the account checklist: Paid Applications Agreement, tax/banking, app record, SKU, price, category, age, Game Center achievements, build upload, TestFlight, submission.

- [ ] **Step 6: Run the gates**

Run:

```bash
cd ios
./scripts/archive.sh --dry-run
./scripts/validate-metadata.py
```

Expected: PASS; the dry run resolves the team, bundle and scheme; the metadata validator passes.

- [ ] **Step 7: Commit**

```bash
git add ios/AppStore ios/scripts ios/ExportOptions.plist ios/README.md docs/ios
git commit -m "chore: add App Store packet and archive scripts"
```

---

### Task 19: Full gate and TestFlight handoff

**Files:**

- Modify: `ios/README.md`, `docs/ios/app-store.md` (final commands/status)
- No new runtime code.

- [ ] **Step 1: Run the content and pack gates**

```bash
pnpm ios:content
pnpm ios:fixtures
pnpm ios:packs
node scripts/validate_assets.mjs --packages
pnpm size
```

Expected: PASS; P1 counts 50/750/1,350/50; 18 packs of 400 files; 150 stickers.

- [ ] **Step 2: Run the simulator matrix**

```bash
cd ios && xcodegen generate
xcodebuild test -project LetterBuckets.xcodeproj -scheme LetterBuckets -destination 'platform=iOS Simulator,name=iPhone 16 Pro,OS=18.5'
xcodebuild test -project LetterBuckets.xcodeproj -scheme LetterBuckets -destination 'platform=iOS Simulator,name=iPhone SE (3rd generation),OS=17.5'
```

Expected: all unit and UI tests pass on both.

- [ ] **Step 3: Archive**

```bash
cd ios
./scripts/archive.sh --dry-run
./scripts/archive.sh
```

Expected: `ios/build/LetterBuckets.xcarchive` and `ios/build/export/LetterBuckets.ipa`; if the distribution profile is missing, the archive succeeds and the script stops at export with a clear message.

- [ ] **Step 4: Upload and TestFlight**

The user creates the App Store Connect record (`com.aiu-media.letterbuckets.ios`, SKU `letterbuckets-ios-1`, primary en-US), accepts the Paid Applications Agreement and fills tax/banking, then uploads the IPA with the API key. Add an internal TestFlight group and install on a device.

- [ ] **Step 5: Device smoke test**

Check: install; world 1 offline; all five languages; all five narrators; P1–P3 download and retry; language/narrator switch; silent-switch audio; interruption/route change; background/foreground; haptics; VoiceOver; Dynamic Type; Game Center signed in/out; reset; TestFlight update.

- [ ] **Step 6: Submit**

Attach the five-language metadata and screenshots, the 23 achievements, privacy/support URLs and review notes. Submit the same build for App Store review. Record the submission date and review status in `docs/ios/app-store.md`. After approval, add the App Store link to the aiu-media site (separate site, human step).

- [ ] **Step 7: Commit the final status**

```bash
git add ios/README.md docs/ios/app-store.md
git commit -m "docs: record the TestFlight and App Store handoff"
```

---

## Self-Review

- **Spec coverage:** Tasks 0–1 cover the Romanian voice, stickers and chapter names; 2–3 the content and pack export; 4–5 the scaffold and content model; 6 the puzzle parity; 7 progress and attempt evidence; 8 audio; 9 downloads; 10–15 the screens; 16 Game Center; 17 resources/localization/accessibility; 18–19 release. Every spec section has a task.
- **Step scan:** Every task names exact files, signatures and test assertions; content tasks use explicit commands and human review gates; no “handle edge cases” placeholders.
- **Type consistency:** `AppLanguage`, `WorldID`, `ContentBundle`, `PuzzleSpec`, `PuzzleState`, `LevelSession`, `ProgressStore`, `PackManifest`, `DownloadManager`, `AchievementCatalog`, `GameCenterService` use the same names across tasks.
- **Review Focus:** Missing content is Tasks 2 and 5; audio interruptions Task 8; download/checksum/language switch Task 9; save corruption and re-entry Task 7; small screen/localization/accessibility Task 17. Each has a test.
- **Proportion:** The plan is longer than the spec because it pins exact files, signatures and gates; it does not transcribe the implementation.
