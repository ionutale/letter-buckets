# 10: App Store Connect, upload, TestFlight and submission

**What to build:** The EN/IT app is live on the App Store: agreements, tax and banking active; the record and 23 Game Center achievements configured with en-US and it localizations; the signed IPA uploaded and processed; internal TestFlight smoke-tested on a physical iPhone; the 1.0 version page filled with two localizations and 20 screenshots; the privacy page live; submitted and released.

**Blocked by:** 08 (live pack host), 09 (signed archive), 11 (copy/privacy/screenshot sign-off) and the human App Store Connect access/API key.

**Status:** in review (human-owned) — submitted 2026-12-16 at 11:11, 24 items, Waiting for Review

- [x] Paid Applications Agreement, tax and banking are active and verified.
- [x] App record exists: `com.aiu-media.letterbuckets.ios`, SKU `letterbuckets-ios-1`, primary en-US, name Letter Buckets.
- [x] Price $2.99 paid upfront, Games > Educational, 4+, worldwide, iPhone portrait + iPad all orientations, no data collected, export compliance. Mac/Vision opt-out; 175 countries.
- [x] Game Center capability plus all 23 achievements (ids, 560 points, 512×512 art, en-US + it localizations); no leaderboards. All 46 localization images COMPLETE; achievements enabled on version 1.0 and added to the submission.
- [ ] API key created; `.p8` stored outside the repo; `altool --validate-app` and `--upload-app` succeed. (Not used: build uploaded via `xcodebuild -exportArchive destination=upload`.)
- [ ] Build processes in App Store Connect; the internal TestFlight group has the build and testers. (Build 1.0.0 (1) processed as Ready to Submit and attached; internal TestFlight group not verified in this repo.)
- [ ] Device smoke test passes: world 1 offline, EN/IT, five Italian narrators, worlds 2–3 download/retry/Preview World 2–3, mid-session switches, silent-switch audio, haptics, VoiceOver, Dynamic Type, Game Center on/off, both reset paths, TestFlight update.
- [x] Version page: en-US and it localizations, metadata, 20 screenshots (6.3-inch iPhone + 13-inch iPad), review notes, build attached, release type AFTER_APPROVAL.
- [x] Submitted for review — 2026-12-16 at 11:11, 24 items (iOS 1.0 + 23 Game Center achievements), Waiting for Review.
- [ ] After approval, release and add the App Store link to the aiu-media site.

## Validation note (2026-12-16)

- App Review draft: 1 iOS App item (1.0.0 (1)) + 23 Game Center Achievement items; submitted → "24 Items Submitted", status Waiting for Review (Today at 11:11 AM).
- Achievements: reference names `Chapter: <English title>` / `World: <English title>` / `Milestone: <English title>`, CSV ids, Hidden No (`showBeforeEarned=true`), `repeatable=false`, points total 560, en-US + it localizations, all 46 images COMPLETE and all 23 READY_FOR_REVIEW before submission.
- Version 1.0: Game Center checkbox enabled; copyright `2026 Doina Utale`; "Sign-in required" unchecked; App Review contact Doina Utale / support.aiu.media@gmail.com / +39 3513438155; notes 2,419 chars.
- Compliance: China mainland Security Assessment = No (Active) and AI Generated or Synthetic Content = No (Active), matching the Word-Rope declarations; no China ICP filing number provided.
- Privacy page live at <https://letter-buckets.aiu-media.com/privacy>; pack host live at <https://packs.letter-buckets.aiu-media.com/v1>.
