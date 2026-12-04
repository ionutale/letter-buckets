# 09: Sticker album and mastery badges

**What to build:** A per-package album with one sticker per cleared level and four
derived mastery badges per chapter, reachable from the home shelf.

**Blocked by:** None.

**Status:** in progress — code complete, Package 1 sticker render running.

- [x] Save records two monotonic level marks (`cleanLevels`, `noHelpLevels`) and
      sanitizes hand-edited saves.
- [x] Badges derive from the marks plus chapter stamps; nothing is stored as a badge.
- [x] A word's mistake survives closing and reopening its panel.
- [x] Completing a level records its marks and reports newly earned badges.
- [x] The level-complete card shows the sticker and any new badges.
- [x] The album screen: five spreads, ten slots, chapter sticker, four badges.
- [x] The home shelf carries the album with an "x of 50 stickers" caption.
- [x] Album and badge copy in Romanian, Italian, English, German and Russian.
- [x] `check_build_size.mjs` fails when the Package 1 sticker set is incomplete.
- [ ] 50 Package 1 stickers rendered and reviewed on a contact sheet.
- [ ] `python3 scripts/contact_sheet.py --kind stickers` reviewed.

## Notes

Package 2 and 3 stickers are the same generator:

```bash
../flux2-klein-mlx-studio/.venv/bin/python scripts/generate_stickers.py --package p2 --all
../flux2-klein-mlx-studio/.venv/bin/python scripts/generate_stickers.py --package p3 --all
```

Until then their albums render numbered slots, never broken images.

Marks are additive: replaying a level can add a missing mark but never removes one,
so a sloppy replay cannot take a badge away, and one shaky level can be repaired by
replaying that level alone.
