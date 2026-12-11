# Letter Buckets

A calm word game for children aged 4–8, shared by the web game and the native iOS app. A level is a place with three buckets; each bucket hides one word whose missing letters are filled from a tray.

## Content

**World**:
One of the three 50-level content sets, shown to the child as Mondo 1, Mondo 2 and Mondo 3. A world opens only after the previous world is complete.
_Avoid_: Package (in child-facing copy), level set, episode

**Package**:
The technical unit of content, assets and download for one world, identified `p1`, `p2` or `p3`. The app downloads a package's assets for one language and narrator.
_Avoid_: World (in code and download copy), bundle

**Chapter**:
Ten consecutive levels inside a world. Each chapter has a name, a stamp and four mastery badges.
_Avoid_: Section, group, stage

**Level**:
One screen with three buckets, each hiding one word. Completing all three buckets clears the level.
_Avoid_: Stage, round, puzzle (for the whole level)

**Bucket**:
One word puzzle inside a level, opened by tapping its lid. A bucket is closed, open or done.
_Avoid_: Card, slot, box

**Word**:
The uppercase target word hidden in a bucket, three to eight letters long.
_Avoid_: Answer, solution

**Puzzle**:
The gap, decoy and tray state of one open word.
_Avoid_: Level, game

**Gap**:
A missing-letter slot in the word row.
_Avoid_: Hole, blank

**Decoy**:
A tray letter that is not in the word and is visually confusable with one that is.
_Avoid_: Distractor, extra letter

**Tray**:
The row of movable letter tiles for the open word.
_Avoid_: Rack, pool

**Tile**:
A movable letter block in the tray.
_Avoid_: Letter (for the object), piece

**Placement**:
Moving one tile into one gap. A placement is correct, wrong, or wrong for this slot but correct for another gap in the same word.
_Avoid_: Drop, move

**Hint**:
The idle or lightbulb guidance that pulses a slot, pulses a tile, then places one letter.
_Avoid_: Clue (reserved for the image), help

**Clue image**:
The picture that identifies a word, shown on its bucket and in its word panel.
_Avoid_: Hint, illustration (for the word)

**Plate**:
The wide theme illustration for a level.
_Avoid_: Banner, background

## Play

**Mode**:
Easy, Medium or Hard. The mode sets the manual hint budget; it does not change gaps or decoys.
_Avoid_: Difficulty (the gap ramp is not selectable)

**Hint budget**:
The number of manual hints available in one chapter under one mode. Easy is unlimited; Medium is 15; Hard is 5.
_Avoid_: Hints left

**Session**:
One visit to a level, from opening it until leaving it. A session remembers the words already done, the mistakes made and whether a manual hint was used.
_Avoid_: Run, attempt

**Attempt**:
One tile placement, counted as correct or wrong.
_Avoid_: Try

**First-try word**:
A word completed without a wrong placement. The mark survives leaving and re-entering the level.
_Avoid_: Clean word

**First-try level**:
A level whose three words are all first-try.
_Avoid_: Clean level, perfect level

**No-help level**:
A level completed without pressing the manual hint button. Idle hints do not count as help.
_Avoid_: Hint-free level

**Current level**:
The first uncleared level of a world, `clearedThrough + 1`, capped at 50.
_Avoid_: Next level (reserved for the button)

**Cleared**:
All three buckets of a level are done. Clearing a level advances the current level and unlocks the next one.
_Avoid_: Completed (ambiguous with a word), finished

**Unlocked word**:
A word that has been completed at least once and remains in the Word Book.
_Avoid_: Collected word

**Play again**:
Resets the three words of an already cleared level without removing the world's progress, stamps, stickers or badges.
_Avoid_: Replay

**Chapter stamp**:
The mark earned by clearing the tenth level of a chapter.
_Avoid_: Star

**Mastery badge**:
One of four chapter marks: stamp, all first-try, all no-help, and both.
_Avoid_: Achievement (reserved for Game Center), medal

**Sticker**:
One collectible per cleared level, shown in the album.
_Avoid_: Badge, reward

**Album**:
The per-world sticker collection screen.
_Avoid_: Sticker book

**Word Book**:
The per-world, per-language collection of unlocked words, grouped by chapter and level.
_Avoid_: Dictionary, glossary

**Progress screen**:
The grown-up view of words completed, first-try words, words with mistakes, correct and wrong letters, and accuracy.
_Avoid_: Stats, analytics

**Grown-ups area**:
The part of Settings that holds language, narrator, mode, downloads, Game Center, reset, How to play, About and licenses.
_Avoid_: Parent gate (there is no gate), Settings (for the whole app)

## Audio and downloads

**Narrator**:
One of the five Italian voices that read the words. Other languages have one voice and no narrator choice.
_Avoid_: Voice (for the locale's only voice), speaker

**Voice**:
The spoken audio for a word, played by its bucket, word panel, Word Book chip and level-complete row.
_Avoid_: Narrator (when the language has only one)

**Bundle**:
The world 1 assets shipped inside the app, covering all five languages and all five Italian narrators.
_Avoid_: Pack

**Pack**:
The downloadable assets for one world, one language and one narrator. A pack contains plates, clue images, word clips and stickers.
_Avoid_: Package (already the technical content unit), bundle

**Pack manifest**:
The list of files, byte sizes and checksums that lets the app verify a downloaded pack.
_Avoid_: Index, catalog

**Download all worlds**:
The grown-ups action that fetches the packs for worlds 2 and 3 in the active language and narrator without unlocking their levels.
_Avoid_: Preload, update

## Store and recognition

**Achievement**:
A Game Center milestone, mirrored from local progress. Achievements are optional and never block play.
_Avoid_: Badge, sticker

**Milestone**:
A level-count or word-count achievement such as 50 levels or all 450 words.
_Avoid_: Achievement (for the category)

**World completion**:
Clearing all fifty levels of one world in one language.
_Avoid_: Finishing the game
