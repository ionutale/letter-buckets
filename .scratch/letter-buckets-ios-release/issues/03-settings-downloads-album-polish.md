# 03: Settings, downloads and album polish

**What to build:** The narrator picker appears only for Italian (other languages have no narrator choice and no empty gap); BadgeRow wraps into a grid or two rows at large Dynamic Type without clipping; "Download Again" is accurate or actually re-downloads; downloads pause/resume on scene phase instead of silently stalling, or the retry-based behavior is documented and surfaced.

**Blocked by:** None (can start immediately).

**Status:** done

- [x] The narrator section is hidden for en/ro/de/ru; Italian behavior is unchanged; layout tests cover it.
- [x] BadgeRow wraps at accessibility text sizes and stays readable at the default size on 6.5-inch and 6.9-inch screens.
- [x] When both worlds are ready the action/label says "All worlds ready" (localized) or performs a confirmed re-download.
- [x] Downloads pause when the app leaves the foreground and resume/retry on return, or the retry-based behavior is documented and surfaced; no silent stall.
- [x] Existing unit and UI suites stay green.

**Commit:** `7d4019f` — `fix(ios): pause downloads on scene phase and wrap completion badges`

**Tests:** full `LetterBucketsTests` unit suite passed (186 tests, including the new suspend/resume and pre-suspend-retry cases); focused UI tests `SettingsTests` and `TypographyTests` passed on iPhone 16 Pro iOS 18.5, including the all-languages narrator check, the ready-worlds label, and default-size vs accessibility-size badge rows. The default-size badge row is unchanged, so the store screenshots do not need recapturing.
