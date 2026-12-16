# 15: Refresh the EN/IT App Store screenshots

**What to build:** The App Store screenshot set for the v1.0 EN/IT release is recaptured from the final UI (chapter stickers on the map and the album, EN/IT picker): five screens × 6.9-inch and 6.5-inch × en-US and it = 20 PNGs at exact sizes, with no status bar or home indicator. The parked RO/DE/RU PNGs stay in the repo untouched and are not uploaded.

**Blocked by:** 12 (chapter labels), 13 (app EN/IT scope), 14 (pipeline EN/IT scope; capture script active locales).

**Status:** done

- [x] 20 EN/IT PNGs recaptured at exact 1320×2868 and 1242×2688.
- [x] No system chrome artifacts (top rows / bottom rows pixel audit).
- [x] Album and level-complete remain consistent (10/50 + badges vs completion card).
- [x] Parked RO/DE/RU screenshot files are unchanged.
- [x] Metadata validator PASS; visual check of the chapter labels in the map and album shots.

## Notes

Recaptured on iOS 18.5 with `./scripts/capture-screenshots.sh` (`Captured 20 PNGs.`,
`ScreenshotTests` passed on both simulators). 12 of the 20 PNGs changed; the other
eight are byte-identical to the previous run.

Verification:

- 20 PNGs under `en-US`/`it`; all 6.9-inch are 1320×2868 and all 6.5-inch are
  1242×2688.
- Chrome audit over the 20 PNGs: 0 files with a dark pixel (all channels < 80) in
  the top 120 rows; 0 files with a dark pixel (all channels < 100) in the bottom
  40 rows; no home-indicator bar.
- Bottom-40-row max brightness deviation is 0 for 19 files. `en-US/6.5-inch/level-complete.png`
  has one stray confetti particle (orange, 32×25 px, ~28 px above the bottom edge):
  app celebration art, not system chrome.
- Parked RO/DE/RU PNGs: `git status` clean, all 30 SHA-256 hashes unchanged.
- `./scripts/validate-metadata.py` → `PASS: 219 checks across 2 listings, 20 screenshots and 23 achievement images.`
- Visual: map and album show the illustrated chapter stickers (EN "Home & Garden",
  IT "Casa e giardino", …), not SF Symbols. Level-complete is the chapter-1 card
  (Level 10, Chapter 1, all four badges); album is 10 of 50 stickers with the same
  four badges earned. Home shows the EN/IT picker.
