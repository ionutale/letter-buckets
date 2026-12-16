# 09: Release gate and signed archive (Task 19)

**What to build:** The 1.0 EN/IT release candidate is proven on the frozen content: content and pack gates pass, the full unit and UI matrix is green on iPhone 16 Pro (iOS 18.5) and iPhone SE 3rd gen (iOS 17.5), the metadata validator passes for the two active locales, and a signed archive/IPA is produced from `main` with the chosen build number.

**Blocked by:** None (07, 12, 13, 14, 15 and the Apple signing setup are done).

**Status:** done

- [x] `pnpm ios:content`, `pnpm ios:fixtures`, `pnpm ios:packs`, `node scripts/validate_assets.mjs --packages` and `pnpm size` pass.
- [x] `xcodegen generate`; full unit + UI suite green on both destinations.
- [x] `./scripts/archive.sh --dry-run` passes; the signed archive and IPA are produced with the chosen build number.
- [x] `./scripts/validate-metadata.py` passes for en-US + it (20 screenshots).
- [x] GitHub Actions on `main` is green.
- [x] No `.p8`, key id, issuer id or other secret is in `git status` or the tree.
- [x] `docs/ios/app-store.md` status log records the commit, build number and result.

## Validation note (2026-12-16)

- Gates: `pnpm ios:content` (2 languages, 50/300/900/50), `pnpm ios:fixtures` (2,250), `pnpm ios:packs` / `ios:packs:check` (12 packs, 4,800 files, 22.5 MiB), `validate_assets --packages` (`assets valid`), `pnpm build && pnpm size` (`size budget OK`).
- Node exporter/pack tests: 28/28 pass.
- Metadata validator: `PASS: 219 checks across 2 listings, 20 screenshots and 23 achievement images.`
- Unit tests: 194/194 pass on iPhone 16 Pro 18.5.
- Full UI matrix (37 tests, 2 ScreenshotTests skipped on non-store devices): iPhone 16 Pro 18.5 → 37 executed, 0 failures; iPhone SE 3rd gen 17.5 → 37 executed, 0 failures. The first SE run exposed a real accessibility-size failure (`Play must stay reachable at accessibility sizes`); fixed by hiding the decorative cover stage at accessibility sizes (`4e21604`) and re-verified on both devices.
- CI on `main`: run `49689785553` at `ce87aea` → success (159 e2e passed, 1 skipped; lint/check/test/build/size/validate all green). Prettier formatted 32 tracked files (`0e7bd48`) and an obsolete web e2e fixture assumption was fixed (`ce87aea`).
- Archive dry-run: `DRY RUN PASS: project, scheme, team, bundle and export options resolved.` (team `V3YLAFRD23`, bundle `com.aiu-media.letterbuckets.ios`, version `1.0.0`, build `1`).
- Signed archive + export: **PASS**. Final verification on 2026-12-16:
  - The original bundle id `com.aiu-media.letterbuckets` was unavailable in team `V3YLAFRD23` (registered elsewhere), so it was changed to `com.aiu-media.letterbuckets.ios` across project, scripts, metadata and docs (`1518be6`).
  - `./scripts/archive.sh --build-number 1` → `** ARCHIVE SUCCEEDED **`, `PASS: ios/build/LetterBuckets.xcarchive`, `PASS: ios/build/export/LetterBuckets.ipa` (8.8 MB). The script now normalizes Xcode's `Letter Buckets.ipa` output name to `LetterBuckets.ipa`.
  - IPA inspection: bundle `com.aiu-media.letterbuckets.ios`, signed **Apple Distribution: Doina utale (V3YLAFRD23)**, profile `iOS Team Store Provisioning Profile: com.aiu-media.letterbuckets.ios`, `get-task-allow=false`, `com.apple.developer.game-center=true`.
  - Nothing has been uploaded yet.
- No `.p8`, key id, issuer id or secret was added to the tree or git status during the gate.
