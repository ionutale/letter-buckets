# Letter Buckets — account, TestFlight and submission checklist

This is the human-owned account work. Everything in `ios/AppStore`,
`ios/scripts` and this folder is prepared; the items below need App Store
Connect, the Apple Developer portal, a device, or the separate aiu-media site.

Constants: bundle `com.aiu-media.letterbuckets.ios`, SKU `letterbuckets-ios-1`,
team `V3YLAFRD23`, primary language English (U.S.), price **$2.99** paid
upfront, **Games > Educational**, **4+**, worldwide.

## 0. Before touching App Store Connect

- [ ] `cd ios && xcodegen generate`
- [ ] Full unit and UI suite is green on a quiet simulator (Task 19 runs the
      final matrix; the Task 18 tree is green).
- [ ] `cd ios && ./scripts/validate-metadata.py` → `PASS`.
- [ ] `cd ios && ./scripts/archive.sh --dry-run` → `DRY RUN PASS`.
- [ ] `cd ios && ./scripts/capture-screenshots.sh` (only if the UI changed;
      commits refreshed PNGs under `AppStore/screenshots/`).
- [ ] **Xcode signing prerequisites:** sign in to Xcode → Settings → Accounts
      with the Apple ID that owns team `V3YLAFRD23`, and enable the **Game
      Center** capability for the App ID `com.aiu-media.letterbuckets.ios` in the
      Apple Developer portal. Without these, the archive fails with
      `No Accounts` or a provisioning profile missing the Game Center
      capability.
- [ ] `cd ios && ./scripts/archive.sh --build-number 1` produces
      `ios/build/export/LetterBuckets.ipa` (requires the distribution
      certificate/profile; see `upload.md` if export stops).
- [ ] No `.p8`, key id or issuer id is in `git status` or the commit.

## 1. Agreements, tax and banking

App Store Connect → Business (Agreements, Tax, and Banking).

- [ ] **Paid Applications Agreement** is active. The app is paid, so the free
      apps agreement alone is not enough.
- [ ] Tax forms are complete for every required region (U.S. tax form, and any
      local forms shown).
- [ ] Banking information is verified; the account holder matches the legal
      entity.
- [ ] Contact info (legal, technical, financial) is current.
- [ ] If the Paid Applications Agreement is pending, no paid app can be
      submitted; wait for the Active state.

## 2. App record

App Store Connect → My Apps → **+** → New App.

- [ ] Platform **iOS**.
- [ ] Name **Letter Buckets**.
- [ ] Primary language **English (U.S.)**.
- [ ] Bundle ID **com.aiu-media.letterbuckets.ios** (the App ID must already exist
      in the developer portal and match `project.yml`).
- [ ] SKU **letterbuckets-ios-1** (internal only, never shown).
- [ ] User access: the submitting account has Admin or App Manager, plus
      Developer/App Manager access to the team.

If the bundle ID is missing from the portal: Certificates, Identifiers &
Profiles → Identifiers → **+** → App IDs → App → use
`com.aiu-media.letterbuckets.ios`; enable **Game Center** (the entitlement is
committed). Do not enable capabilities the app does not use.

## 3. App information and pricing

App Store Connect → App Information.

- [ ] Name: **Letter Buckets**.
- [ ] Subtitle: use `ios/AppStore/metadata/en-US/subtitle.txt` for the primary
      language; other locales use their own files.
- [ ] Primary category: **Games**.
- [ ] Secondary category: **Educational**.
- [ ] Content rights: the app contains original AIU Media art, audio and
      content; it does not use third-party content that requires rights
      clearance beyond the recorded open-source licences (Nunito OFL and the
      engines named in the in-app Licenses screen).
- [ ] Age rating: **4+**. Answer the questionnaire truthfully (no violence,
      gambling, contests, ads, user-generated content, unrestricted web access
      or data collection).
- [ ] Price: **$2.99** (base storefront), **paid upfront**, no in-app purchases.
- [ ] Availability: **all territories** (worldwide). Exclude only if legal
      requires it.
- [ ] App Privacy: **no data collected**, **no tracking**. The app has no
      accounts, analytics or third-party SDKs. `PrivacyInfo.xcprivacy` declares
      the UserDefaults required-reason API (`CA92.1`).
- [ ] Privacy Policy URL: <https://letter-buckets.aiu-media.com/privacy>.
- [ ] Support URL: <https://aiu-media.com/en/#contact>.
- [ ] Marketing URL (optional): <https://letter-buckets.aiu-media.com>.
- [ ] Export compliance: `ITSAppUsesNonExemptEncryption = false`; only standard
      HTTPS/TLS is used.
- [ ] iPhone and iPad: iPhone portrait, iPad all orientations, native iPad layout; upload the 13-inch iPad screenshots as well.

## 4. Game Center

App Store Connect → your app → Services → Game Center.

- [ ] Game Center capability is enabled on the App ID.
- [ ] Create all **23 achievements** with the exact ids, points and 512×512
      images from `docs/ios/achievements.csv` and
      `ios/AppStore/achievements/`.
- [ ] Localize each title and description from `Localizable.xcstrings`
      (`achievement.<id>.title` / `.description`) for 1.0's en-US and it. The
      ro, de-DE and ru strings are parked and not required for submission.
- [ ] Points total must be **560**: 15 chapters × 10, 3 worlds × 50, milestones
      10/25/50/75/100.
- [ ] No leaderboards, multiplayer or access point are configured.
- [ ] On a device: signed out shows no launch modal; the grown-ups
      Connect/Achievements action presents sign-in/achievements; completing a
      word/level shows the banner; an offline report retries later.

## 5. Build upload and TestFlight

Follow `ios/scripts/upload.md`.

- [ ] App Store Connect API key created with App Manager (or Admin), `.p8`
      stored at `~/.appstoreconnect/private_keys/AuthKey_<KEY_ID>.p8`, never in
      the repo.
- [ ] `xcrun altool --validate-app` passes.
- [ ] `xcrun altool --upload-app` succeeds; delivery UUID recorded.
- [ ] Build finishes processing in App Store Connect (no missing-icon,
      privacy-manifest or encryption warnings).
- [ ] TestFlight → **Internal Testing** → group `Letter Buckets internal`; add
      the build and the internal testers.
- [ ] Install the TestFlight build on a physical iPhone.
- [ ] Device smoke test:
  - [ ] install and first launch; home, Play and the gear;
  - [ ] world 1 fully offline (airplane mode);
  - [ ] English and Italian: home, map, level, word panel, album, settings;
  - [ ] all five Italian narrators preview and play;
  - [ ] worlds 2–3 download, retry offline, play after download, and the
        grown-ups Preview World 2/3 path opens them without unlocking;
  - [ ] language/narrator switch mid-session; silent-switch audio; route
        change; background/foreground;
  - [ ] haptics; VoiceOver; accessibility Dynamic Type;
  - [ ] Game Center signed in and signed out;
  - [ ] three-second reset and the accessible Reset progress confirmation,
        then language/narrator/mode/sound survive;
  - [ ] a TestFlight update installs over the previous build.

## 6. Version metadata and screenshots

App Store Connect → the 1.0 version page.

- [ ] Two localizations added for 1.0: **en-US, it**. The ro, de-DE and ru
      translations stay in `AppStore/metadata/` but are parked, not submitted.
- [ ] Name, subtitle, keywords, promotional text, description and release notes
      pasted from each active `ios/AppStore/metadata/<locale>/`.
- [ ] Keywords are comma-separated, no spaces, under 100 characters.
- [ ] 20 screenshots uploaded, five per active localization and size:
      `ios/AppStore/screenshots/<locale>/6.3-inch/` and `13-inch/`, in the order
      home, level map, word panel, level complete, album.
- [ ] App previews (en-US and it, iPhone 886×1920) attached when the version is
      editable: `ios/AppStore/previews/<locale>/iphone/letter-buckets-preview.mp4`.
      Blocked while 1.0 is Waiting for Review (App Store Connect disables media
      edits in that state).
- [ ] Header and Search Results creative assets (en-US and it) uploaded and
      published after 1.0 is approved: `ios/AppStore/creative-assets/<locale>/`
      (`header.png` 3840×1646, `search-results.png` 3840×2560). Also blocked
      while 1.0 is Waiting for Review.
- [ ] Review notes pasted from `docs/ios/review-notes.txt`.
- [ ] Build attached to the version; version 1.0.0, build 1 (or the chosen
      build number).
- [ ] "What's New" release notes pasted.
- [ ] No placeholder text, no "TODO", no test account needed.

## 7. Privacy page

- [x] Privacy policy page lives at <https://letter-buckets.aiu-media.com/privacy>
      (also reachable at <https://letter-buckets.pages.dev/privacy>); web route
      `/privacy` in this repo, deployed with the site.
- [x] States: the app collects no data, no accounts/analytics/tracking; World 1
      is bundled and offline; Worlds 2–3 are an optional download from Cloudflare
      (`packs.letter-buckets.aiu-media.com`) requested only when a grown-up starts
      it; progress, settings and downloaded packs stay on the device; Game Center
      is Apple's optional service and is off unless a grown-up signs in.
- [x] Localized on the site for en, it, ro, de and ru.

## 8. Submission

- [ ] All checklist sections above are complete (device TestFlight smoke test
      still to confirm).
- [x] Build selected, metadata and screenshots attached, privacy/support URLs
      reachable.
- [x] Submit for review — submitted 2026-12-16 at 11:11: 24 items (iOS 1.0 build
      1.0.0 (1) + 23 Game Center achievements), Waiting for Review. Recorded in
      the Status log in `app-store.md`.
- [ ] Watch for reviewer questions; the review notes explain how to reach the
      grown-ups area and the optional worlds.
- [ ] After approval, release (manual AFTER_APPROVAL) and add the App Store link
      to the aiu-media site.

## 9. Rollback / hold

- If review rejects the build, keep the IPA and archive; fix, raise the build
  number (`./scripts/archive.sh --build-number N`), re-upload and resubmit.
- If the privacy page is not updated before submission, do not ship the world
  download; the page update is a release gate, not optional copy.
- If a Game Center achievement id is wrong, fix it before the first report;
  changing ids later orphans earned achievements. The ids are pinned by
  `docs/ios/achievements.csv` and `AchievementCatalogTests`.
