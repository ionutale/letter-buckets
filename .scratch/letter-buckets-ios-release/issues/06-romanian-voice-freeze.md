# 06: Romanian Gemini voice freeze (parked for post-launch)

**What to build:** The Romanian voice is finished after 1.0: all 374 raw words are generated, ASR-verified, listened to by a human, and the 450 final clips installed in the packages, with the provenance manifest enforced and attribution saying Gemini ships. This is not part of the 1.0 EN/IT release; it is the prerequisite for ticket 16 (re-enable RO/DE/RU).

**Blocked by:** Parked — post-launch. Externally blocked by a running Vault/Gemini key and the human listening review.

**Status:** parked

- [ ] 374/374 distinct raw words in `candidates/gemini/ro/raw` (done as of 2026-12-15; keep).
- [ ] `verify_ro_words.py` passes; failed words are regenerated.
- [ ] Human listening sign-off is recorded in the ticket or ledger.
- [ ] 450 clips are installed; the shipped Romanian packages contain no MOSS clips.
- [ ] The voice-freeze manifest from ticket 05 is generated for the approved clips and enforced on the release export.
- [ ] Attribution and `docs/status.md` say the Gemini voice ships; no "planned" left.
- [ ] The voice clip commit contains no secrets; ignored raw candidates are not committed.
