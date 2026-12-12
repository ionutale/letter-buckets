# Letter Buckets — App Store packet

Status: **release packet prepared; archive/upload blocked on the Task 0 Romanian
voice freeze, the rebuilt world 2–3 packs and their pack-host deploy, and the
human App Store Connect steps.** The App Store Connect record, agreements,
tax/banking, API key and final submission are human steps (see
`account-checklist.md`). The aiu-media privacy page update is also a human step
on a separate site.

## Product decisions

| Field | Value |
| --- | --- |
| App name | Letter Buckets |
| Bundle id | `com.aiu-media.letterbuckets` |
| SKU | `letterbuckets-ios-1` |
| Apple team | `V3YLAFRD23` |
| Primary language | English (U.S.) — `en-US` |
| Other listings | `it`, `ro`, `de-DE`, `ru` |
| Price | **$2.99**, paid upfront (no IAP, no subscription) |
| Category | **Games > Educational** |
| Age rating | **4+** |
| Availability | Worldwide |
| Devices | iPhone only, portrait, iOS 17.0+ |
| Encryption | `ITSAppUsesNonExemptEncryption = false` |
| Data | No accounts, no analytics, no tracking, no data collected |

The machine-readable version is `ios/AppStore/metadata/store.json`. The
validator pins these values.

## Packet map

```text
ios/
  AppStore/
    metadata/
      store.json                 shared account decisions
      en-US/ it/ ro/ de-DE/ ru/  five store listings
        name.txt subtitle.txt keywords.txt
        promotional_text.txt description.txt release_notes.txt
        review_notes.txt
        support_url.txt privacy_url.txt marketing_url.txt
    screenshots/
      {en-US,it,ro,de-DE,ru}/
        {6.9-inch,6.5-inch}/
          home.png level-map.png word-panel.png
          level-complete.png album.png
    achievements/*.png          23 Game Center images, 512×512 RGB
  scripts/
    archive.sh                  Release archive + App Store IPA
    upload.md                   API-key validation and altool upload
    validate-metadata.py        listings + screenshots + achievements gate
    capture-screenshots.sh      the reproducible screenshot matrix
    generate-achievement-icons.py  chapter/world icons from exported art
  ExportOptions.plist           app-store-connect export, automatic signing
  README.md                     build/test/ship commands
docs/ios/
  app-store.md                  this file
  review-notes.txt              English App Store Connect review notes
  account-checklist.md          account, TestFlight and submission checklist
  achievements.csv              23 achievement rows (id, title, description,
                                points, image)
```

## Store metadata

Limits enforced by `./scripts/validate-metadata.py`:

| Field | Limit | Paragraphs |
| --- | --- | --- |
| name | 30 | — |
| subtitle | 30 | — |
| keywords | 100 | — |
| promotional text | 170 | — |
| description | 4000 | 3–5 |
| release notes | 4000 | — |
| review notes | 4000 | — |

The brand **Letter Buckets** is untranslated in every name and description.
Every support/privacy/marketing URL is HTTPS. Support and privacy are the
aiu-media pages from the design:

- Support: <https://aiu-media.com/en/#contact>
- Privacy: <https://aiu-media.com/en/privacy>
- Marketing: <https://letter-buckets.aiu-media.com>

Run the gate:

```bash
cd ios
./scripts/validate-metadata.py
# PASS: 446 checks across 5 listings, 50 screenshots and 23 achievement images.
```

The Romanian, German and Russian **UI** translations still need the native
speaker pass tracked as R73 in the SDD progress file. The store copy in this
packet was written for this task and should go through the same review before
submission.

### Human copy review before submission

Read all five `description.txt` and `review_notes.txt` files, plus
`docs/ios/review-notes.txt`. Pay particular attention to:

- Romanian "abțibilduri" (the app's term) vs. common "autocolante";
- German compound nouns (`Stickeralbum`, `Kapitelstempel`);
- Russian formal/informal register and the plural in "23 достижения";
- any claim that could sound like a data collection or online requirement.

## Screenshots

Five screens in five languages at two required sizes, app UI only, no device
frames and no marketing text:

| Screen | File |
| --- | --- |
| Home | `home.png` |
| Level map | `level-map.png` |
| Word panel | `word-panel.png` |
| Level complete | `level-complete.png` |
| Sticker album | `album.png` |

The narrative is ordered: home, map, word panel, level complete, album. The
level-complete image shows chapter 1 stamped with all four badges; the album
image is captured from a levels 1–10 save, opens chapter 1 and shows 10/50
stickers with the same four earned badges. `ScreenshotTests` asserts the filled
level-10 slot, the 10/50 count and the four earned badge rows before saving the
album frame.

| Size | Simulator | Pixels |
| --- | --- | --- |
| 6.9-inch | iPhone 16 Pro Max | 1320 × 2868 |
| 6.5-inch | iPhone 11 Pro Max | 1242 × 2688 |

`ScreenshotTests` captures the set, asserts every file exists and decodes at the
exact native dimensions. It skips on any other simulator so the regular UI
suite stays green on an iPhone 16 Pro.

```bash
cd ios
./scripts/capture-screenshots.sh
```

The test launches the app with:

- `--ui-test` — isolated save, silent audio, offline pack client;
- `--ui-test-no-hints` — no idle hint chain can change the board between taps;
- `--ui-test-hide-system-ui` — hide the status bar and home indicator **only
  for the capture** (normal launches and other tests keep them);
- `--ui-test-language=en|it|ro|de|ru` — seeds the save in that language and
  switches all chrome copy;
- `--ui-test-screenshot` — levels 1–9 finished, level 10 current, home route;
- `--ui-test-screenshot-complete` — level 10 open with its completion card
  presented directly;
- `--ui-test-screenshot-album` — levels 1–10 finished, album after completion.

**System UI decision.** The plan asks for “no system status bar artifacts.”
The capture path now hides the status bar and home indicator with
`--ui-test-hide-system-ui` (`.statusBarHidden` + `.persistentSystemOverlays`),
so the full-screen capture contains only the app UI. Hiding them does not change
the native pixel size: every PNG is still exactly 1320×2868 or 1242×2688, which
the test and validator assert. Normal launches and the rest of the UI suite keep
the real system chrome.

The localized sets show the language-switched chrome, not only translated
content. The Home language chip reads EN/IT/RO/DE/RU; the Settings picker is
covered by `LocalizationTests`.

## Archive and export

```bash
cd ios
./scripts/archive.sh --dry-run
# Letter Buckets archive
#   team:       V3YLAFRD23
#   bundle:     com.aiu-media.letterbuckets (com.aiu-media.letterbuckets)
#   scheme:     LetterBuckets
#   version:    1.0.0 (1)
#   archive:    .../ios/build/LetterBuckets.xcarchive
#   export:     .../ios/build/export/LetterBuckets.ipa
# DRY RUN PASS: ...
```

The real archive uses Release, automatic signing and `-allowProvisioningUpdates`:

```bash
./scripts/archive.sh
./scripts/archive.sh --build-number 42
```

Outputs:

- `ios/build/LetterBuckets.xcarchive`
- `ios/build/export/LetterBuckets.ipa`

The script reads `TEAM_ID` (default `V3YLAFRD23`), `BUNDLE_ID` (default
`com.aiu-media.letterbuckets`) and `SCHEME` (default `LetterBuckets`) from the
environment. If the Apple Distribution certificate or App Store profile is
missing, the archive still succeeds and the script stops at export with the
fix (`./scripts/archive.sh` after signing, or Xcode Organizer). The archive is
kept.

Upload with an App Store Connect API key:

```bash
export ASC_KEY_ID="<KEY_ID>"
export ASC_ISSUER_ID="<ISSUER_UUID>"
xcrun altool --validate-app -f ios/build/export/LetterBuckets.ipa -t ios \
  --apiKey "$ASC_KEY_ID" --apiIssuer "$ASC_ISSUER_ID"
xcrun altool --upload-app -f ios/build/export/LetterBuckets.ipa -t ios \
  --apiKey "$ASC_KEY_ID" --apiIssuer "$ASC_ISSUER_ID"
```

The key lives at `~/.appstoreconnect/private_keys/AuthKey_<KEY_ID>.p8`. Full
steps and the GUI fallback are in `ios/scripts/upload.md`. **No key, key id or
issuer id is stored in this repository.**

## Game Center

- 23 achievements, 560 points: 15 chapters (10 each), 3 worlds (50 each),
  5 milestones (10/25/50/75/100).
- Images: `ios/AppStore/achievements/<id>.png`, 512×512 RGB. The 15 chapter
  and 3 world icons use the exported die-cut sticker art (R67); rebuild them
  with `ios/scripts/generate-achievement-icons.py`. The five milestone icons
  keep their bucket-and-star art.
- Rows and English copy: `docs/ios/achievements.csv`.
- Localized titles/descriptions: `Localizable.xcstrings` under
  `achievement.<id>.title` / `.description`.
- The App ID must have Game Center enabled (the entitlement is committed).
  Create the 23 achievements in App Store Connect with the same ids, points and
  images before testing reports on a device.

## Submission checklist summary

1. Paid Applications Agreement active; tax and banking complete.
2. App record `com.aiu-media.letterbuckets`, SKU `letterbuckets-ios-1`,
   primary language English (U.S.).
3. Price $2.99, Games > Educational, 4+, worldwide.
4. 23 Game Center achievements created.
5. Archive and upload the build; process it in App Store Connect.
6. Internal TestFlight group and a device smoke test.
7. Attach the five listings, screenshots, support/privacy URLs, review notes
   and the build; submit for review.
8. After approval, add the App Store link on the aiu-media site.
9. Update `https://aiu-media.com/en/privacy` with an app section that mentions
   the optional worlds 2–3 download and Cloudflare. **Human step, separate
   site.**

`account-checklist.md` has the full version.

## Human steps

- Create/confirm the App Store Connect record and API key (never commit it).
- Accept the Paid Applications Agreement and complete tax/banking.
- Create the 23 Game Center achievements.
- Upload the IPA with `ios/scripts/upload.md`.
- Create the internal TestFlight group, install on a device and run the smoke
  test.
- Review RO/DE/RU store copy and UI copy.
- Update the aiu-media privacy page with the optional world 2–3 download and
  Cloudflare section.
- Submit for review, then add the App Store link to the aiu-media site.

## Status log

| Date | Event |
| --- | --- |
| 2026-12-12 | Store packet, screenshot matrix, archive/upload scripts and checklist created. Metadata validator PASS. Not submitted. |
| 2026-12-12 | Status corrected: the Romanian voice freeze and the world 2–3 pack-host deploy still block archive/upload. |
