# 12: Integrate the chapter label stickers

**What to build:** The level map chapter tabs and the album chapter headers show the approved cut-paper chapter stickers — one per world and chapter (15 total) — instead of SF Symbols, with the images bundled as app assets and tests proving every world/chapter has its label. The generation script is committed so the set can be regenerated or extended.

**Blocked by:** None (images are generated; integration work is in progress and uncommitted).

**Status:** done

- [x] 15 WebP source images live under `static/art/chapters/` and 15 `chapter_<world>_<chapter>` imagesets (256 px) live in the app asset catalog.
- [x] Chapter emblem lookup maps world + chapter to the asset; out-of-range chapters fall back safely.
- [x] Chapter tabs and album spreads use the sticker; no SF Symbol remains in chapter headers; layout reads well at default and accessibility sizes.
- [x] Resource tests verify all 15 assets exist and the fallback; build + full unit suite + focused map/album UI tests green.
- [x] Visual check on a simulator; note the 20 EN/IT store screenshots need recapture in ticket 15.
- [x] The generation script is documented and committed; only ticket files are staged (no TTS or unrelated work).

Test note (unit + focused UI, LetterBuckets iPhone 16 Pro, iOS 18.5): unit 191/191 pass; ResourceTests 10/10 pass (`testEveryWorldAndChapterHasALabelSticker`, `testChapterStyleOutOfRangeFallsBackToTheFirstChapter`); LevelMapTests 3/3 and CollectionTests 4/4 pass. Orchestrator validation: 191 unit + 7 focused UI re-run, 0 failures; map screenshot checked (`--ui-test-later-chapter`) shows the sticker tabs; committed.
