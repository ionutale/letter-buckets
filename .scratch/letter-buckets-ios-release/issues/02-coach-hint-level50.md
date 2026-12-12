# 02: Coach marks, hint button and level-50 download

**What to build:** A child sees both coach cards in sequence (dismissing the bucket card must not suppress the panel card), and existing saves that already dismissed the coach must not see it again. The hint button is disabled once the current word is complete. Clearing level 50 starts the next world's optional download automatically, while keeping the existing preparation card and the child unlock gate.

**Blocked by:** None (can start immediately).

**Status:** done

- [x] Two coach steps are tracked independently; dismissing step 1 still shows step 2; old saves with the single `coachDone` flag migrate without re-showing the coach.
- [x] The hint button is disabled when the current word is complete, not only at zero budget.
- [x] Clearing level 50 triggers readiness for the next world as soon as the completion is recorded; the preparation card still works and the world stays locked until cleared.
- [x] Tests cover the coach migration, the hint state and the level-50 trigger.
- [x] Full unit suite green; focused UI check of the coach sequence.

**Commit:** `b2430f02bf3d8dd339b3080354db5db17ef3f982` — `fix(ios): separate coach steps and start level-50 download on clear`

**Tests:** focused coach-step/migration, hint-availability and level-50 tests passed; full `LetterBucketsTests` unit suite passed (184 tests); focused `WordPanelTests/testPanelShowsTheClueWordRowTrayHintAndCoachStep` passed on iPhone 16 Pro iOS 18.5; screenshots were not recaptured.
