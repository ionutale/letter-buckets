# 09: Release gate and signed archive (Task 19)

**What to build:** The 1.0 EN/IT release candidate is proven on the frozen content: content and pack gates pass, the full unit and UI matrix is green on iPhone 16 Pro (iOS 18.5) and iPhone SE 3rd gen (iOS 17.5), the metadata validator passes for the two active locales, and a signed archive/IPA is produced from `main` with the chosen build number.

**Blocked by:** 07, 12, 13, 14, 15 (all done) and the human Apple signing setup: an Apple ID account in Xcode for team V3YLAFRD23 and the Game Center capability on the App ID `com.aiu-media.letterbuckets.ios` (the archive currently fails with `No Accounts` and `Provisioning profile … doesn't include the Game Center capability`).

**Status:** blocked (Apple signing — human)

- [x] `pnpm ios:content`, `pnpm ios:fixtures`, `pnpm ios:packs`, `node scripts/validate_assets.mjs --packages` and `pnpm size` pass.
- [x] `xcodegen generate`; full unit + UI suite green on both destinations.
- [ ] `./scripts/archive.sh --dry-run` passes; the signed archive and IPA are produced with the chosen build number. (dry-run PASS; signed archive blocked on Apple signing)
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
- Signed archive attempt: **failed before build** with:
  - `error: No Accounts: Add a new account in Accounts settings.`
  - `error: Provisioning profile "iOS Team Provisioning Profile: *" doesn't include the Game Center capability.`
  - `error: Provisioning profile "iOS Team Provisioning Profile: *" doesn't include the com.apple.developer.game-center entitlement.`
- To unblock: sign in to Xcode → Settings → Accounts with the Apple ID that owns team `V3YLAFRD23`; enable **Game Center** on the App ID `com.aiu-media.letterbuckets.ios` in the Apple Developer portal (the capability is already declared in the entitlements); then re-run `cd ios && ./scripts/archive.sh --build-number 1`. No IPA exists yet; nothing was uploaded.
- No `.p8`, key id, issuer id or secret was added to the tree or git status during the gate.
