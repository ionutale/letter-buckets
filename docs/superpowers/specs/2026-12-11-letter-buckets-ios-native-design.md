# Letter Buckets — native iOS app design

**Date:** 2026-12-11
**Status:** Draft for approval
**Target:** Native SwiftUI iPhone and iPad app, internal TestFlight first, then the App Store

## Intent

Ship Letter Buckets as a fully native iPhone and iPad game for children aged 3–7: the same three
50-level worlds, five languages, five Italian narrators, puzzle rules, Word Book,
sticker album and grown-up progress view as the web game, with native tap and
drag, audio, haptics, offline play, downloadable worlds 2–3 and Game Center
achievements. It is a paid app, not a wrapper and not a second content product.

The web game stays live at <https://letter-buckets.aiu-media.com> and
<https://letter-buckets.pages.dev>. The native app is the App Store expression of
the same game, maintained alongside it and fed by the same content pipeline.

## Why native

The web game is a static SvelteKit SPA. It already has the content, art and voice
clips, but it cannot offer a real App Store listing, a native audio session,
Game Center, a fully native touch feel or a first-install experience that is
complete in every language.

A WKWebView/Capacitor shell was considered and rejected: the user wants a native
game, a thin wrapper carries App Store review risk, and it would inherit the
web's service-worker, URL-routing and localStorage model. SpriteKit, Unity and
React Native were also rejected: large accessible buttons and a tile tray do not
need a game engine, and SwiftUI gives a smaller, more maintainable app with
native accessibility.

## Goals

- A native SwiftUI iPhone and iPad app: iPhone portrait, iPad all orientations, iOS 17.0 or newer.
- Three worlds, 50 levels each, three words per level: 450 word entries per
  language and 2,250 across the five languages.
- Five languages: English, Italian, Romanian, German and Russian, with per-world,
  per-language progress.
- Five Italian narrators: `narratrice` (default), `chiara`, `marco`, `lucia`,
  `giovane`.
- The same puzzle rules, deterministic gaps and decoys, tap and drag paths,
  hints, three modes, Word Book, album, progress view and coach marks.
- World 1 bundled offline in all five languages and all five narrators; worlds 2
  and 3 downloaded as small packs on unlock, plus a “Download all worlds” action
  in the grown-ups area.
- One hundred new stickers for worlds 2–3, shared with the web, and ten real
  chapter names for worlds 2–3 in five languages.
- The Romanian Gemini voice completed and shipped for all 450 Romanian entries
  before the content freeze.
- Game Center achievements mirrored from local progress, with silent
  authentication and no leaderboards.
- Paid upfront at $2.99, no ads, no in-app purchases, no accounts, no analytics
  and no tracking.
- App Store category Games > Educational; age rating 4+; worldwide; store
  metadata in all five languages.
- Internal TestFlight first, then the public App Store.

## Non-goals

- iPhone landscape in v1. The iPhone stays portrait; the iPad supports all
  orientations and resizes with the centered phone columns.
- Android, Windows or a second web client.
- A WKWebView, Capacitor or React Native shell.
- Accounts, cloud sync, iCloud progress, multiple child profiles or cross-device
  saves.
- Leaderboards, ads, subscriptions or in-app purchases.
- Live content updates. Worlds 2–3 are fixed packs for the app version; changing
  them requires a new release.
- A separate native word list or a second art/voice pipeline.
- Shared Swift code with the web app; only content and assets are shared.
- RTL layouts or languages beyond the five.

## Anti-goals

These would make the project a failure even if it technically ships:

- A web view that looks like an app but is still the website.
- A native app whose word lists, art or audio drift from the web game.
- An online-only game, or a world 1 that needs a connection.
- A dark-pattern kids app with ads, purchases or tracking.
- An album that is visibly incomplete in worlds 2–3.
- A Romanian voice that changes mid-language because only some clips were
  replaced.

## Decisions

| Decision           | Choice                                                                                             |
| ------------------ | -------------------------------------------------------------------------------------------------- |
| Code home          | `letter-buckets/ios` inside the shared repo, developed in the `letter-buckets-ios-native` worktree |
| Native stack       | SwiftUI, no SpriteKit, no web view                                                                 |
| Project generation | XcodeGen                                                                                           |
| Apple team         | Doina utale, team `V3YLAFRD23`, automatic signing                                                  |
| Bundle identifier  | `com.aiu-media.letterbuckets.ios`                                                                  |
| Minimum iOS        | 17.0                                                                                               |
| Devices            | iPhone (portrait) and iPad (all orientations) (`TARGETED_DEVICE_FAMILY = 1,2`)                     |
| Content source     | `src/lib/content` and `static/`, exported at build time                                            |
| World 1            | Bundled, all five languages and all five Italian narrators                                         |
| Worlds 2–3         | Downloaded per world, language and narrator on unlock                                              |
| Pack host          | Cloudflare Pages project `letter-buckets-packs`, versioned `v1`                                    |
| Images             | Existing WebP, decoded natively on iOS 17                                                          |
| Audio              | Existing MP3 clips through `AVAudioPlayer`                                                         |
| Audio session      | `.playback`; plays through the Ring/Silent switch, with a visible mute                             |
| Romanian voice     | Gemini TTS for all 450 entries                                                                     |
| Game Center        | 23 achievements, silent authentication, no leaderboards                                            |
| Price              | $2.99 / €2.99, paid upfront, no IAP                                                                |
| Store category     | Games > Educational, age 4+                                                                        |
| Store languages    | en-US, it, ro, de-DE, ru                                                                           |
| Availability       | Worldwide                                                                                          |
| First release      | Internal TestFlight, then App Store submission                                                     |
| App Store Connect  | The user creates the app record and uploads; the repository contains the full checklist            |

## Repository layout

```text
letter-buckets/
  ios/
    project.yml                     # XcodeGen project
    LetterBuckets/
      App/                          # entry point, routing, AppModel
      Model/                        # content, puzzle, session, progress, words
      Content/                      # generated-content loader, image cache
      Audio/                        # AVAudioSession, players, ducking
      Downloads/                    # pack client, manifests, checksums, storage
      GameCenter/                   # achievement catalog and service
      UI/                           # home, map, level, panel, book, album, settings
      Resources/                    # Info.plist, privacy manifest, assets, fonts
    LetterBucketsTests/             # unit tests
    LetterBucketsUITests/           # flow and screenshot tests
    Generated/Content/              # generated, gitignored
    Generated/Packs/                # generated, gitignored
    scripts/                        # archive, screenshot, metadata validation
    ExportOptions.plist
  scripts/
    build-ios-content.mjs           # one-way content and world 1 asset export
    build-ios-packs.mjs             # world 2–3 pack builder and manifests
    build-puzzle-fixtures.mjs       # web puzzle fixtures for native parity tests
  docs/
    adr/
    ios/                            # App Store packet, achievements, review notes
```

`ios/Generated/` is not committed. It is rebuilt from the web content before a
build or archive, so the native app cannot drift from the source.

## Content pipeline

1. `pnpm content:export` writes the web JSON content, themes and voices.
2. `node scripts/build-ios-content.mjs`:
   - reads the exported content;
   - validates three worlds, 50 levels each, three words per level, five
     languages, five Italian narrators, unique words within a level, the allowed
     alphabets and the chapter names;
   - writes one slim `content.json` with all worlds, languages, levels, themes,
     words, chapter names and the voice catalog;
   - copies the world 1 plates, 750 clue images, 1,350 word clips, 50 stickers,
     SFX and music into `ios/Generated/Content/`;
   - fails on a missing reference, an unexpected count or a size mismatch.
3. `node scripts/build-ios-packs.mjs`:
   - builds one pack per world 2–3, language and narrator;
   - each pack contains 50 plates, 150 clue images, 150 word clips and 50
     stickers: 400 files;
   - writes a manifest with a relative path, byte size and SHA-256 for every file,
     plus a total byte count and a pack version;
   - stages the packs under `ios/Generated/Packs/v1/{world}/{locale}/{voice}/`;
   - validates every pack against the content and fails on a missing or extra
     file.
4. `node scripts/build-puzzle-fixtures.mjs` calls the web puzzle engine and writes
   golden fixtures for every locale, level and word; the Swift puzzle tests read
   the same fixtures and assert exact gaps, decoys and tray order.
5. The pack staging tree is deployed to a separate Cloudflare Pages project,
   `letter-buckets-packs`, as immutable `v1` content. The app reads
   `https://packs.letter-buckets.aiu-media.com/v1/...` (or the project's
   `pages.dev` host until the custom domain is attached).

The content JSON is bundled in full: the app can show all three worlds, their
maps and their themes before worlds 2–3 are downloaded. Only their assets are
missing.

### Content prerequisites

These are part of the release, not optional polish:

- **Romanian Gemini voice:** 374 distinct words, fanned out to 450 entries. The
  migration is in progress; the remaining words are generated, verified with ASR,
  reviewed by ear, installed into `static/audio/` and committed. The iOS export
  must not mix Gemini and MOSS clips.
- **World 2–3 stickers:** 100 new stickers, 50 per world, generated with the
  existing `generate_stickers.py --package p2|p3 --all`, reviewed on a contact
  sheet and committed under `static/art/p2/stickers` and
  `static/art/p3/stickers`. The web album picks them up automatically.
- **World 2–3 chapter names:** ten names, five per world, translated into five
  languages. World 1 keeps its existing chapter names.
- **About text:** the Romanian voice attribution changes from MOSS/cloned
  reference to Gemini TTS; update the web and native About copy.
- **Asset validation:** `node scripts/validate_assets.mjs --packages` and the new
  sticker counts must pass before the content freeze.

## Asset delivery and downloads

- World 1: 50 plates (~0.42 MB), 750 clue images (~1.71 MB), 1,350 clips
  (~8.08 MB), 50 stickers (~0.13 MB), SFX and music (~0.22 MB). About 10.5 MB of
  assets, plus the app binary and fonts.
- World 2–3 pack: 50 plates, 150 clue images, 150 clips and 50 stickers, about
  1.9 MB per world, language and narrator. Eighteen possible packs exist; the app
  normally downloads one per unlocked world.
- A world's pack starts downloading automatically when the previous world's
  level 50 is cleared. The child can keep playing the previous world while it
  downloads.
- The word panel and level map for a world are playable only when its pack is
  ready. A world that is unlocked but not ready shows a friendly preparation
  card with progress, a retry action and an offline message.
- Changing language or Italian narrator changes the required pack. World 1 is
  always ready in every language and narrator; worlds 2–3 may need a new pack.
- “Download all worlds” in the grown-ups area downloads the world 2 and world 3
  packs for the active language and narrator without unlocking any level. It
  prepares a trip and lets App Review test the later worlds without clearing
  fifty levels.
- Packs are stored under Application Support, excluded from iCloud backup, and
  written file by file with an atomic replace. A failed checksum deletes the
  partial file and surfaces a retry; a completed pack is immutable for the app
  version.
- The pack version is checked against the bundled content version. A mismatch is
  a content error with a readable message, not a crash.
- No background `URLSession`; a download pauses when the app leaves the
  foreground and resumes when it returns. The packs are small enough that a
  foreground download is quick.

## Game model

- `World`: `p1`, `p2`, `p3`; 50 levels; unlock in order per language.
- `Chapter`: 10 levels; a localized name; a stamp and four mastery badges.
- `Level`: three words; a localized theme; a plate.
- `Word`: uppercase display form; optional spoken override; a clue image; one
  clip per language and narrator.
- `Puzzle`: the word, gap indices, decoy letters, tile tray and placements.
- `Session`: three buckets, open/closed/done; the current word; hint state;
  mistakes by word; manual-hint use for the level.
- `Progress`: per world and language; `clearedThrough`, completed word indices,
  ever-unlocked words, chapter stamps, first-try levels, no-help levels, hint
  usage and metrics.
- `Settings`: language, mode, muted, three volumes, active world, narrator,
  coach-mark completion.
- `Pack`: world, language, narrator, manifest, status, progress and error.
- `Achievement`: 23 stable ids, localized names and descriptions, points and a
  512×512 image.
- `Voice`: Italian narrator id, native name, preview clip and clip folder.
- `Mode`: easy, medium, hard; hint budget only.
- `Sticker`: one per cleared level, per world.
- `Badge`: stamp, all first-try, all no-help, both.

## Gameplay rules

- Each level has three buckets. A bucket is closed, open or done. A done bucket
  can be reopened to see its word and hear it again.
- Gaps per level follow the chapter ramp `1, 1, 1, 1, 2, 2, 2, 3, 3, 4`, capped so
  at least two letters remain revealed.
- Gap positions are deterministic from `locale:level:wordIndex:word` using the
  same FNV-1a hash, `mulberry32` generator and seeded Fisher–Yates shuffle as the
  web. The same word hides the same slots on replay.
- Decoys: none through level 30, one at 31–40, two at 41–50. A decoy is a
  confusable letter not present in the word. The tray has exactly one tile per
  gap plus the decoys.
- The tray order is deterministic from `tiles:level:wordIndex:word`.
- Tap a tile, then a gap; or drag a tile onto a gap. Both paths are always
  available. A correct placement locks the gap. A wrong tile bounces back. A
  tile that belongs in another empty gap of the same word pulses that gap.
- Hints: 10 idle seconds pulse the first empty gap; 10 more pulse the matching
  tile; 10 more place it automatically. After an automatic placement the chain
  stops until the child interacts again. The lightbulb advances the next step
  immediately.
- Manual hint budgets: Easy unlimited, Medium 15 per chapter, Hard 5 per
  chapter. Automatic hints never spend a manual hint. The budget is per mode,
  chapter, world and language, and is cleared only by Reset progress.
- Modes do not change gaps, decoys or word length.
- A word is complete when every gap is filled. The word is spoken, a warm chime
  plays, sparkles appear and the panel shows “Back to buckets”. The panel does
  not auto-close.
- Completing the third word clears the level. The level-complete overlay shows
  the stamp at levels 10/20/30/40/50, the sticker, any new badges and the three
  words with speaker buttons.
- At level 50 of world 1 or 2, the primary action goes to the next world when it
  is ready, or opens its preparation card. At level 50 of world 3, the primary
  action goes to the Word Book.
- “Play again” resets the level's three words and the attempt evidence for that
  level; it never removes ever-unlocked words, `clearedThrough`, stamps, stickers
  or badges.
- Coach marks appear on the first level 1 visit: one on the buckets and one in
  the word panel. “How to play” in Settings replays them.

### Known web bugs fixed in native

- First-try and no-help evidence survives leaving and re-entering a level, and
  app backgrounding. A mistake or a manual hint is remembered until the word or
  level is completed or “Play again” is used.
- The word panel is a native full-screen cover: the close button and a
  swipe-down close it; the level's back action returns to the map.
- The `word-complete` chime plays on word completion; `level-complete` remains
  the level cue.

## Persistence

The native save is a new versioned schema, not a migration of the web
`localStorage` save.

```text
SaveData
  version
  settings
    language, mode, muted, volumes, activeWorld, narrator, coachDone
  locales[5]
    worlds[p1, p2, p3]
      clearedThrough           0…50
      levelWords               level -> completed word indices
      unlocked                 "level:wordIndex" ever completed
      chapterStamps            1…5
      cleanLevels              1…50 (first-try levels)
      noHelpLevels             1…50
      hintUsage                "mode:chapter" -> count
      wordMistakes             "level:wordIndex" -> wrong-placement count
      hintedLevels             levels with a manual hint, until reset or Play again
      metrics                  totals and per-chapter counters
```

- The current level is `min(50, clearedThrough + 1)`.
- World 1 is always unlocked; world 2 requires world 1 `clearedThrough == 50`;
  world 3 requires world 2 `clearedThrough == 50`, per language.
- Progress is per world and language. Switching language never deletes another
  language's progress.
- Save after every word completion, level completion, settings change and pack
  state change. Writes are best-effort; a failed write never breaks play.
- Sanitize on load: clamp counts, drop unknown keys, canonicalize word keys,
  enforce monotonic marks and metrics, fall back to a fresh save for a corrupt
  locale only.
- Reset progress is a 3-second hold in the grown-ups area. It clears the active
  language across all three worlds, keeps language, narrator, mode, volumes and
  mute, and resets the coach marks.
- No progress is stored in Game Center; local progress is authoritative.

## UI

Native adaptation of the web's paper-cut language, not a pixel copy:

- Palette: warm paper cream, cocoa ink, sage, ochre and berry, gold accents.
- Nunito Regular/SemiBold/Bold/ExtraBold, bundled; rounded system fallback.
- Hand-drawn bucket shapes, thick-bottom letter tiles, soft shadows, paper cards.
- Light appearance only; the art direction is the product.
- Home: brand, three fanned clue cards for the current level, bucket mascot,
  Play with the current level and theme, world switcher (Mondo 1/2/3), chapter
  stars, mode chip, and a shelf with Levels, Word Book, Album and Progress. A
  download card appears when a world is preparing or ready.
- Level map: five chapter tabs with emblem and stamp, a 2×5 level grid with
  done/current/locked states, and a gentle toast for a locked level.
- Level: header with back, level number, theme, done count and mute; the plate;
  three bucket buttons with clue images and states; “Play again” when all three
  are done; the word panel cover; the level-complete overlay; the coach mark.
- Word panel: close, “Word i of 3”, hint button with budget count, hear-word
  button, clue image, letter row, tray, done card and coach step 2.
- Word Book: per-world count `{done} of 150 words`, five chapters, all 50 levels
  with three chips each, unlocked chips with clue thumbnail, word and speaker,
  locked chips with “?”. It follows the active world and language.
- Album: world chip, count, five paged spreads, ten stickers each, four badge
  rows, dot pager.
- Progress: summary cards for words completed, first try, with mistakes,
  correct/wrong letters and accuracy; per-chapter cards; empty state.
- Settings: language, narrator (Italian only), mode, sound and three volume
  sliders, Download all worlds, Game Center status, reset, How to play, About and
  licenses. The child-facing home has no external links.
- Downloads: preparation card with world name, progress, percentage, retry and
  offline guidance; never a blocking modal on world 1.
- Level complete: stamp, sticker, new badges, three words with speakers, next
  action and back.
- Native additions: safe areas, haptics (light on placement, soft on wrong,
  success on completion), reduced-motion alternatives, Dynamic Type for labels,
  and VoiceOver labels, traits and announcements for buckets, tiles, slots and
  completions.
- Every control is at least 44×44 pt; primary actions are at least 48 pt.
- No in-app external links, web views or purchases.

### Chapter names for worlds 2–3

World 1 keeps the five existing names. Worlds 2–3 use:

- World 2: Around the house, In the city, Machines, Wild places, Fairy tales.
- World 3: Me and others, At the table, Festivals, Sky and earth, Stories and
  heroes.

The ten names are translated into all five languages in the string catalog and
used by the level map, the chapter stamp and the chapter achievements.

## Audio

- One `AVAudioSession`, category `.playback`, mode `.default`, activated on the
  first interaction. The game is audible through the Ring/Silent switch; a mute
  toggle and three volumes are always available.
- One looping music player, one reusable voice player and a small SFX pool.
- Music ducks under voice and SFX and restores on end, failure or interruption.
- Voice plays when a bucket opens and on the speaker button; word completion and
  level completion have their own cues.
- The Italian narrator picker previews the first word of the current level and
  applies immediately. Other languages have no narrator choice.
- Interruptions, route changes, backgrounding and foregrounding pause and
  restore without overlapping or duplicating playback.
- The existing MP3 clips are used unchanged. The 250 ms lead-in already in the
  clips stays; the native player does not add another.
- Missing audio is silent; it never blocks play.

## Localization and accessibility

- UI strings in `Localizable.xcstrings` for EN, IT, RO, DE and RU; theme, chapter
  and word labels come from the generated content.
- First launch uses the system language when supported; otherwise English. The
  in-app picker overrides and persists the choice.
- Nunito includes Latin-ext (Romanian `Ă Â Î Ș Ț`, German `Ä Ö Ü`) and Cyrillic
  (Russian, including `Ё`). The tile glyphs are checked at 44/56/72 pt.
- Dynamic Type scales labels and buttons; letter tiles keep a stable size so the
  word never reflows.
- VoiceOver: buckets announce their number and state; tiles announce their
  letter; gaps announce “empty slot n” or the placed letter; completions are
  announced politely.
- Reduce Motion removes confetti, flying tiles and looping sparkles; fades and
  short scale changes remain.
- Every state has a non-color cue: lid, stamp, lock, check, star.
- All five locales are left-to-right; RTL is out of scope.

## Game Center

Twenty-three achievements, all mirrored from local progress:

| Group                  | Ids                                                               | Points each     |
| ---------------------- | ----------------------------------------------------------------- | --------------- |
| 15 chapter completions | `chapter_p1_1` … `chapter_p3_5`                                   | 10              |
| 3 world completions    | `world_p1`, `world_p2`, `world_p3`                                | 50              |
| 5 milestones           | `levels_10`, `levels_50`, `levels_100`, `levels_150`, `words_450` | 10/25/50/75/100 |

- Chapter and world achievements unlock in any language.
- `levels_*` counts the best single-language cleared-level total.
- `words_450` requires all 450 word entries in one language.
- Authentication is silent at launch; if the player is not signed in, local
  progress continues and achievements stay local. Settings shows the status and,
  behind the grown-ups area, a button to present the Game Center sign-in and
  achievements screen.
- No Game Center access point, leaderboards or player-to-player features.
- Reporting is idempotent and failure-tolerant; it never blocks a completion.
- Titles, descriptions and 512×512 images exist in all five languages. The
  source of truth is `AchievementCatalog.swift` and `docs/ios/achievements.csv`.

## App Store and release

- App record: bundle `com.aiu-media.letterbuckets.ios`, SKU
  `letterbuckets-ios-1`, primary language English (U.S.).
- Price $2.99, paid upfront, no IAP. Category Games > Educational; age 4+;
  worldwide.
- Store metadata and screenshots in en-US, it, ro, de-DE and ru.
- Privacy: Data Not Collected; no tracking; no ATT prompt. The only network use
  is the optional world 2–3 pack download. The privacy policy gets an app
  section that mentions the download and Cloudflare.
- Support URL: `https://aiu-media.com/en/#contact`. Privacy URL:
  `https://aiu-media.com/en/privacy`.
- Screenshots: 6.9-inch (1320×2868) and 6.5-inch (1242×2688), five languages,
  app UI only, no device frames or marketing text.
- Game Center: 23 achievements created in App Store Connect with localized
  names, descriptions and 512×512 images.
- Internal TestFlight first; then submit the same build for App Store review.
- The user creates the App Store Connect record, accepts the Paid Applications
  Agreement and fills tax/banking, and uploads the build. The repository contains
  the archive script, metadata, screenshots, achievement CSV, review notes and a
  step-by-step checklist.
- Review notes explain: no accounts/ads/IAP/tracking; world 1 is included; worlds
  2–3 download on unlock or from Settings > For grown-ups > Download all worlds;
  Game Center is optional.
- After approval, the aiu-media site gets the App Store link.

## Testing

- **Content:** world/level/word counts, five locales, five narrators, allowed
  alphabets, unique words within a level, chapter names, asset existence, pack
  file counts and checksums.
- **Puzzle parity:** golden fixtures from the web engine for every locale, level
  and word; exact gaps, decoys and tray order; placement and wrong-word outcomes.
- **Model:** current level, unlock rules, per-world/language isolation, hint
  budgets, first-try and no-help persistence across re-entry and backgrounding,
  metrics, stamps, stickers, badges, reset and Play again.
- **Downloads:** manifest decode, progress, checksum mismatch, retry, offline,
  language/narrator switching, pack version mismatch.
- **Audio:** music/voice/SFX state, ducking, mute, volumes, interruptions,
  route changes, background/foreground with a spy output.
- **UI:** first run, Play, map, tap placement, drag placement, hints, coach marks,
  completion, Next level, world download, Word Book, album, progress, settings,
  language, narrator, reset, Game Center status, accessibility identifiers.
- **Screenshots:** five languages at 6.9-inch and 6.5-inch.
- **Simulator matrix:** iPhone SE (3rd generation) on iOS 17.5, iPhone 16 Pro and
  iPhone 16 Pro Max on iOS 18.5, plus the newest installed iOS if available.
- **Device:** TestFlight install, silent-switch audio, interruptions, haptics,
  VoiceOver, Dynamic Type, P1 offline, P2/P3 download, language and narrator
  switch, Game Center signed in and signed out.

## Risks and mitigations

- **Romanian voice migration delays the freeze:** 171 words remain, about two
  days at the Gemini Tier 1 limit; verify with ASR, review by ear, install all 450
  and fail the iOS export if any clip is missing or mixed.
- **Content drift:** one generated content tree, hard validation and golden
  puzzle fixtures; no native word list.
- **Download failures or review access:** small immutable packs, checksums,
  retry, a visible preparation card and “Download all worlds” for reviewers.
- **App size:** world 1 is ~10.5 MB of assets and the app is expected around
  15–20 MB; worlds 2–3 add ~1.9 MB each on demand.
- **Audio interruptions:** native `AVAudioSession` handling and device tests;
  never reuse the web's Web Audio workarounds.
- **Game Center restrictions:** silent authentication, local progress
  authoritative, no leaderboards, failure-tolerant reporting.
- **Paid kids review:** no links, ads, accounts or tracking; clear review notes
  and privacy policy.
- **Asset quality:** review the 100 sticker contact sheets; the 256×256 clue
  images are the web's existing art and are displayed at the same scale.
- **Localization length:** test Romanian, German and Russian strings on the
  smallest supported iPhone; every label wraps or truncates deliberately.
- **Licensing:** audit Nunito, FLUX, Qwen3-TTS, Piper, Gemini TTS and Stable Audio
  for commercial use; keep attributions in About and licenses.
- **App Store Connect setup:** start the paid-app agreement, tax/banking, app
  record and Game Center achievements early; they are the human-only steps.

## What is left to the builder

- Complete the Romanian Gemini voice, the 100 stickers and the ten chapter names.
- Implement the content and pack exporters, the SwiftUI app, the puzzle/session
  model, the download manager, audio, Game Center, tests and archive scripts.
- Generate the app icon, launch screen, achievement images and screenshots.
- Create the App Store Connect record and Game Center achievements, upload the
  build and submit.

No product decisions remain open. Live content updates and languages beyond
the five are separate projects.
