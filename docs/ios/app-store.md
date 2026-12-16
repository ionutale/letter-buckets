# Letter Buckets — App Store packet

Status: **App Store Connect record created (Apple ID 6848003330, bundle
`com.aiu-media.letterbuckets.ios`); build 1 uploaded, processed (Ready to Submit)
and attached to version 1.0. Listings (en-US, it), 20 screenshots (iPhone 16 Pro
6.3-inch + iPad 13-inch), description (ages 3–7), subtitle, categories (Games >
Education), 4+ rating, pricing ($2.99), 175-country availability, no-data privacy
and privacy policy URL are configured. Privacy policy page live at
<https://letter-buckets.aiu-media.com/privacy> (localized). The 12 world 2–3
packs are live at <https://packs.letter-buckets.aiu-media.com/v1>. Remaining: the
23 Game Center achievements, App Review contact phone/notes, and submission.**
Version 1.0 ships **English and Italian only**; the Romanian, German and Russian
translations stay in the repo but are parked until after launch (the Romanian
voice freeze is ticket 06, post-launch). The App Store Connect record, agreements,
tax/banking, API key and final submission are human steps (see
`account-checklist.md`). The privacy policy lives at
<https://letter-buckets.aiu-media.com/privacy> (web route `/privacy`).

## Product decisions

| Field            | Value                                                     |
| ---------------- | --------------------------------------------------------- |
| App name         | Letter Buckets                                            |
| Bundle id        | `com.aiu-media.letterbuckets.ios`                         |
| SKU              | `letterbuckets-ios-1`                                     |
| Apple team       | `V3YLAFRD23`                                              |
| Primary language | English (U.S.) — `en-US`                                  |
| Other listings   | `it` active; `ro`, `de-DE`, `ru` parked                   |
| Price            | **$2.99**, paid upfront (no IAP, no subscription)         |
| Category         | **Games > Educational**                                   |
| Age rating       | **4+**                                                    |
| Designed ages    | **3–7** (shown in the store description)                  |
| Availability     | Worldwide                                                 |
| Devices          | iPhone (portrait) and iPad (all orientations), iOS 17.0+  |
| Encryption       | `ITSAppUsesNonExemptEncryption = false`                   |
| Data             | No accounts, no analytics, no tracking, no data collected |

The machine-readable version is `ios/AppStore/metadata/store.json`: `locales`
holds the two active listings (`en-US`, `it`) and `parked_locales` records
`ro`, `de-DE`, `ru`. The validator pins these values.

## Packet map

```text
ios/
  AppStore/
    metadata/
      store.json                 shared account decisions
      en-US/ it/                 the two 1.0 store listings
        name.txt subtitle.txt keywords.txt
        promotional_text.txt description.txt release_notes.txt
        review_notes.txt
        support_url.txt privacy_url.txt marketing_url.txt
      ro/ de-DE/ ru/             parked translations, post-launch
    screenshots/
      {en-US,it}/
        {6.3-inch,13-inch}/
          home.png level-map.png word-panel.png
          level-complete.png album.png
      {ro,de-DE,ru}/             parked PNGs, kept untouched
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

| Field            | Limit | Paragraphs |
| ---------------- | ----- | ---------- |
| name             | 30    | —          |
| subtitle         | 30    | —          |
| keywords         | 100   | —          |
| promotional text | 170   | —          |
| description      | 4000  | 3–5        |
| release notes    | 4000  | —          |
| review notes     | 4000  | —          |

The brand **Letter Buckets** is untranslated in every name and description.
Every support/privacy/marketing URL is HTTPS. Support is the aiu-media contact
page; privacy is the Letter Buckets privacy page shipped with the web app:

- Support: <https://aiu-media.com/en/#contact>
- Privacy: <https://letter-buckets.aiu-media.com/privacy>
- Marketing: <https://letter-buckets.aiu-media.com>

Run the gate:

```bash
cd ios
./scripts/validate-metadata.py
# PASS: 219 checks across 2 listings, 20 screenshots and 23 achievement images.
```

The parked Romanian, German and Russian store copy and screenshots stay in the
packet but are not part of the 1.0 submission. Their **UI** translations still
need the native speaker pass tracked as R73 before they ship; the parked store
copy should go through the same review then.

### Human copy review before submission

Read the two active `description.txt` and `review_notes.txt` files, plus
`docs/ios/review-notes.txt`. For the en-US and it copy, watch for any claim that
could sound like a data collection or online requirement. When the parked sets
return, review Romanian "abțibilduri" (the app's term) vs. common "autocolante",
German compound nouns (`Stickeralbum`, `Kapitelstempel`) and the Russian
formal/informal register and plural in "23 достижения".

## Screenshots

Five screens in English and Italian at two required sizes, app UI only, no
device frames and no marketing text:

| Screen         | File                 |
| -------------- | -------------------- |
| Home           | `home.png`           |
| Level map      | `level-map.png`      |
| Word panel     | `word-panel.png`     |
| Level complete | `level-complete.png` |
| Sticker album  | `album.png`          |

The narrative is ordered: home, map, word panel, level complete, album. The
level-complete image shows chapter 1 stamped with all four badges; the album
image is captured from a levels 1–10 save, opens chapter 1 and shows 10/50
stickers with the same four earned badges. `ScreenshotTests` asserts the filled
level-10 slot, the 10/50 count and the four earned badge rows before saving the
album frame.

| Size     | Simulator             | Pixels      |
| -------- | --------------------- | ----------- |
| 6.3-inch | iPhone 16 Pro         | 1206 × 2622 |
| 13-inch  | iPad Pro 13-inch (M4) | 2064 × 2752 |

`ScreenshotTests` captures the set, asserts every file exists and decodes at the
exact native dimensions. It skips on any other simulator (the legacy 6.9-inch
and 6.5-inch PNGs remain in the repo but App Store Connect no longer accepts
them for the iPhone with Dynamic Island slot).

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
content. The Home language chip reads EN/IT; the Settings picker is covered by
`LocalizationTests`.

## Archive and export

```bash
cd ios
./scripts/archive.sh --dry-run
# Letter Buckets archive
#   team:       V3YLAFRD23
#   bundle:     com.aiu-media.letterbuckets.ios (com.aiu-media.letterbuckets.ios)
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
`com.aiu-media.letterbuckets.ios`) and `SCHEME` (default `LetterBuckets`) from the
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
2. App record `com.aiu-media.letterbuckets.ios`, SKU `letterbuckets-ios-1`,
   primary language English (U.S.).
3. Price $2.99, Games > Educational, 4+, worldwide.
4. 23 Game Center achievements created.
5. Archive and upload the build; process it in App Store Connect.
6. Internal TestFlight group and a device smoke test.
7. Attach both listings (en-US, it), the 20 screenshots (iPhone 16 Pro 6.3-inch + iPad 13-inch), support/privacy URLs,
   review notes and the build; submit for review.
8. After approval, add the App Store link on the aiu-media site.
9. Privacy page live at `https://letter-buckets.aiu-media.com/privacy` (app
   section incl. the optional worlds 2–3 Cloudflare download; localized).

`account-checklist.md` has the full version.

## Human steps

- Create/confirm the App Store Connect record and API key (never commit it).
- Accept the Paid Applications Agreement and complete tax/banking.
- Create the 23 Game Center achievements.
- Upload the IPA with `ios/scripts/upload.md`.
- Create the internal TestFlight group, install on a device and run the smoke
  test.
- Review the parked RO/DE/RU store copy and UI copy before those languages
  ship (post-launch; see R73).
- Keep the privacy page (`https://letter-buckets.aiu-media.com/privacy`) live
  with the optional world 2–3 Cloudflare download section.
- Submit for review, then add the App Store link to the aiu-media site.

## Status log

| Date       | Event                                                                                                                                                                                                                                                                                                                                                                                                               |
| ---------- | ------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------- |
| 2026-12-12 | Store packet, screenshot matrix, archive/upload scripts and checklist created. Metadata validator PASS. Not submitted.                                                                                                                                                                                                                                                                                              |
| 2026-12-12 | Status corrected: the Romanian voice freeze and the world 2–3 pack-host deploy still block archive/upload.                                                                                                                                                                                                                                                                                                          |
| 2026-12-16 | 1.0 scoped to English and Italian: two listings, 20 screenshots, 12 packs. RO/DE/RU are parked and the Romanian voice freeze is post-launch. Validator PASS (219 checks).                                                                                                                                                                                                                                           |
| 2026-12-16 | EN/IT release gate green at `ce87aea`: Node 28/28, unit 194, full UI 37 tests (2 skipped) on iPhone 16 Pro 18.5 and iPhone SE 3rd gen 17.5, CI green, archive dry-run PASS. Signed archive blocked: Xcode has no Apple account and the provisioning profile lacks Game Center; no IPA yet.                                                                                                                          |
| 2026-12-16 | Bundle id changed to `com.aiu-media.letterbuckets.ios` (the old id was unavailable in team V3YLAFRD23). Xcode account signed in; archive + export PASS: `ios/build/export/LetterBuckets.ipa` (build 1), signed Apple Distribution, Store profile with Game Center. 12 packs deployed to `letter-buckets-packs.pages.dev`; custom domain waiting on the DNS CNAME.                                                   |
| 2026-12-16 | iPad support added (universal build, iPad all orientations, centered columns), store screenshots now cover App Store Connect requirements: iPhone 16 Pro 6.3-inch + iPad 13-inch (20 total), description and About copy now say ages 3–7 and English + Italian only. Validator PASS (219 checks).                                                                                                                   |
| 2026-12-16 | App Store Connect: record created; universal build 1 uploaded, processed and attached to 1.0; listings, 20 screenshots (6.3-inch iPhone + 13-inch iPad), description ages 3–7, subtitle EN/IT, Games > Education, 4+, $2.99, 175 countries, Mac/Vision opt-out, no-data privacy and privacy URL saved. Remaining: DNS CNAME for packs, privacy page, 23 Game Center achievements, App Review contact phone, submit. |
| 2026-12-16 | Privacy policy page added to the web app (`/privacy`, localized EN/IT/RO/DE/RU with the app section) and deployed at `letter-buckets.pages.dev/privacy` / `letter-buckets.aiu-media.com/privacy`; store `privacy_url` and App Store Connect privacy URLs updated.                                                                                                                                                   |
| 2026-12-16 | Pack host live: CNAME `packs.letter-buckets` → `letter-buckets-packs.pages.dev` (Proxied) added in Cloudflare; `https://packs.letter-buckets.aiu-media.com/v1/p2/en/default/manifest.json` returns 200 and a live asset checksum matches the pack (12 EN/IT packs, 4,800 files).                                                                                                                                    |
