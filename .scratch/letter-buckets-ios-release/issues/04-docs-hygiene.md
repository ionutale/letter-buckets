# 04: Documentation and hygiene cleanup

**What to build:** Docs and small hygiene items match the shipped app: README says the album fixture is levels 1–10 and includes the content/fixtures bootstrap before xcodegen; app-store.md no longer says "ready to archive and upload" while blocked; ContentBundle describes nested world-1 paths correctly; About mentions Game Center network use; the narrator list has one source; unused native chapter keys and the long test line are cleaned; the album badge screenshot assertion checks earned state; the hide-system-UI flag is gated on `--ui-test`.

**Blocked by:** None (can start immediately).

**Status:** done

- [x] README fixture description is 1–10 and the clean-clone steps run `pnpm ios:content` and `pnpm ios:fixtures` before `xcodegen`.
- [x] `docs/ios/app-store.md` status reflects the Task 0/pack-host blockers, not "ready to upload".
- [x] ContentBundle path wording and the About Game Center network mention are accurate.
- [x] `Settings.voiceIDs` is no longer a second narrator list; unused `chapterP2_*`/`chapterP3_*` keys are removed; the long test line is wrapped.
- [x] The screenshot album assertion checks the earned badge state; `--ui-test-hide-system-ui` only applies with `--ui-test`.
- [x] Unit/UI suites green after the cleanup.

**Commit:** `0835ad4` — `fix(ios): single-source narrators and tighten release hygiene`

**Tests:** full `LetterBucketsTests` unit suite passed (189 tests); focused UI checks passed on iPhone 16 Pro iOS 18.5 — `CollectionTests` album test and all 7 `SettingsTests`; `ScreenshotTests` compiled and skipped 5/5 because that simulator is not a store size, so no store PNGs were recaptured.
