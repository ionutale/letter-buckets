# 14: Scope the release pipeline and store packet to EN/IT

**What to build:** Every release pipeline agrees that 1.0 is English + Italian: the native content exporter emits only en/it content and assets; the download pack builder produces 12 packs (en default + Italian five narrators × worlds 2–3); the store metadata declares en-US and it as active and ro/de-DE/ru as parked; the metadata validator requires only the two active locales and 20 screenshots; screenshot tests and the capture script target only en-US and it. Parked translations, source content, audio, metadata and screenshots remain in the repo untouched.

**Blocked by:** None (run after 13 in practice).

**Status:** done

- [x] `build-ios-content` exports only en/it locales and assets; parked source stays untouched; exporter tests are updated and prove parked locales are not emitted.
- [x] `build-ios-packs` builds 12 packs × 400 files; pack tests are updated; parked source stays.
- [x] `store.json` has `locales: ["en-US", "it"]` and a documented `parked_locales: ["ro", "de-DE", "ru"]`; parked metadata directories remain.
- [x] `validate-metadata.py` validates the two active locales and the 20 active screenshots; parked files are not required for PASS.
- [x] Screenshot tests and the capture script target only en-US and it; parked PNGs are not overwritten.
- [x] UI tests (localization, typography, settings) exercise EN/IT; parked catalog strings are still validated in resource tests.
- [x] Docs updated (README, app-store.md, account-checklist, review notes): v1.0 EN/IT, 12 packs, 20 screenshots, achievements localized en-US/it.
- [x] The voice-freeze gate is not enforced for 1.0 (Romanian parked; ticket 06 for post-launch).
- [x] Node exporter/pack tests + full unit suite + focused UI tests green.

## Test note (orchestrator validation)

- `node --test scripts/build-ios-content.test.mjs scripts/build-ios-packs.test.mjs` → 28/28 pass (4 suites).
- `node scripts/build-ios-content.mjs --check` → up to date, 2 languages, 50/300/900/50 world 1 assets; `content.json` locales `en,it`; 0 parked asset dirs.
- Packs to temp dir: 12 packs × 400 files (4,800 files, 22.5 MiB), `--check` PASS.
- `./scripts/validate-metadata.py` → `PASS: 219 checks across 2 listings, 20 screenshots and 23 achievement images.`
- iOS unit suite: 194 tests, 0 failures (`** TEST SUCCEEDED **`); focused UI (Settings, Localization, Typography): 13 tests, 0 failures.
- Parked metadata and screenshot directories untouched.
