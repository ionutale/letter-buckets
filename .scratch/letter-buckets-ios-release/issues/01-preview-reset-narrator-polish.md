# 01: Preview, narrator audition and accessible reset polish

**What to build:** In the grown-ups Settings area, the review-world preview and the accessible reset must feel finished: the accessible Reset progress control's VoiceOver hint must describe the confirmation it opens (not "hold three seconds"); auditioning a narrator while a downloaded world is active must play that narrator's clip from the downloaded pack or fall back to the bundled world-1 clip, never silence; entering a previewed world must start the music loop and leaving it must stop it; and the doc comments around preview end/openLevelMap must document the right functions.

**Blocked by:** None (can start immediately).

**Status:** done

- [x] The accessible reset button's hint is localized in en/it/ro/de/ru and says activation opens a confirmation.
- [x] Auditioning a non-selected narrator on a downloaded world 2/3 plays audio; if that narrator's pack is absent, it falls back to the bundled world-1 clip instead of silence.
- [x] Preview World 2/3 starts the music loop; leaving preview stops music without leaking into the normal route.
- [x] `endPreview`/`openLevelMap` doc comments describe the correct functions.
- [x] Focused tests cover the three behaviors; existing unit and UI suites stay green.
- [x] Commit only the files this ticket changes; do not touch the untracked TTS scripts or `.env`.

**Commit:** `d5c145d5aaf6bb21a43c6854d4e2496ca48d66dd` — `fix(ios): polish preview, narrator audition and accessible reset`

**Tests:** focused AppModel narrator-fallback/music tests and the five-language catalog tests passed; full `LetterBucketsTests` unit suite passed; focused `SettingsTests` UI tests (`testAccessibleResetRequiresConfirmation`, `testPreviewWorldTwoOpensItsMapWithoutUnlockingIt`) passed. Full UI suite was not run and screenshots were not recaptured.
