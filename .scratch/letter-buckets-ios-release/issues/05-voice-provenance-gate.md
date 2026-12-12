# 05: Voice-freeze provenance gate

**What to build:** The iOS content exporter can pin an approved Romanian Gemini clip set: a manifest of clip paths and checksums is generated once after the listening freeze, and a release export fails with a clear error if any clip is outside it (for example a leftover MOSS clip), so a mixed build cannot ship silently. Development exports without a manifest stay possible and are clearly marked.

**Blocked by:** None (can start immediately; activation happens after ticket 06).

**Status:** done

- [x] A documented command writes a manifest (path, SHA-256, byte size) from the approved clips. Duration is intentionally omitted because no duration tool exists in the build pipeline and the gate adds no dependency.
- [x] The exporter can enforce the manifest in release mode; a clip outside it fails with the path and reason.
- [x] Tests cover a manifest match, an extra/changed clip and the no-manifest development mode.
- [x] The freeze workflow is documented in `docs/ios/voice-freeze.md` and linked from `ios/README.md`.

**Commit:** `db216f3` — `feat(ios): add Romanian voice-freeze provenance gate`

**Tests:** `node --test scripts/build-ios-content.test.mjs scripts/build-ios-packs.test.mjs` — 26/26 pass; development `node scripts/build-ios-content.mjs --check` still passes and prints the unfrozen marker.
