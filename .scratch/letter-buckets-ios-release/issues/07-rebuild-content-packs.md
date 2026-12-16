# 07: Rebuild content, fixtures and 12 EN/IT packs

**What to build:** After the EN/IT release scope lands, the generated native content, golden puzzle fixtures and downloadable packs are rebuilt and verified: content and assets only en/it, 12 packs of 400 files (en default + Italian five narrators × worlds 2–3), no RO/DE/RU assets in the release output, packs staged for deploy.

**Blocked by:** 14 (release pipeline scope EN/IT).

**Status:** done

- [x] `pnpm ios:content` and `pnpm ios:fixtures` pass; the export has only en/it locales and assets.
- [x] `pnpm ios:packs` and `pnpm ios:packs:check` pass; 12 packs × 400 files.
- [x] `node scripts/validate_assets.mjs --packages` and `pnpm size` pass.
- [x] No RO/DE/RU pack or asset is staged for release; the parked source work stays in the repo.
- [x] Packs are staged for deploy and are not deployed by this ticket.
- [x] The voice-freeze gate is not enforced for 1.0 (Romanian parked); ticket 05 stays available for the post-launch freeze.

## Verification note (orchestrator)

- `pnpm ios:content` → 50 plates, 300 clues, 900 clips, 50 stickers, 8 sfx, 1 music; locales en,it; voice freeze not enforced (development export).
- `pnpm ios:fixtures` → 2,250 fixtures (source parity for all five web languages, test-only).
- `pnpm ios:packs` → `12 packs, 4,800 files, 22.5 MiB`; `pnpm ios:packs:check` → up to date.
- `node scripts/validate_assets.mjs --packages` → `assets valid`.
- `pnpm build && pnpm size` → `size budget OK` (a stale `build/` from 8 Dec failed on the P2 sticker set; a fresh build fixes it).
- Packs are staged in `ios/Generated/Packs` (gitignored); nothing was deployed.
