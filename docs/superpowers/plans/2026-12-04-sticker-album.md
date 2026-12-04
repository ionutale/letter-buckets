# Sticker Album Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** Add a per-package sticker album with one sticker per cleared level and four derived mastery badges per chapter.

**Architecture:** Stickers are derived from `clearedThrough`; mastery is two monotonic per-level mark arrays (`cleanLevels`, `noHelpLevels`) written by the level page when a level completes, with badges derived on read. A new `/album` route renders five spreads per package, the level-complete card shows the sticker, and the home shelf gains a fourth item.

**Tech Stack:** SvelteKit 3, Svelte 5 runes, TypeScript, Vitest, Playwright, Paraglide messages, local FLUX image pipeline (`scripts/generate_art.py`).

**Spec:** `docs/superpowers/specs/2026-11-17-sticker-album-design.md`

## Global Constraints

- Svelte 5 runes only; `#lib` alias for imports; `pnpm` for every command.
- Save format stays `version: 1`. New fields are optional on read and always present on write.
- Badges are **never stored**: no badge ids in the save, only level marks.
- Every message key must exist in all five locales (`ro`, `it`, `en`, `de`, `ru`) before `pnpm check` passes.
- Tone: statements, not instructions; no exclamation marks, no scores, no "locked", no percentages.
- Sticker art: 256×256 WebP, ≤ 20 KB, no alpha, cream background, single centred subject.
- Art is not precached by the service worker; do not touch `src/service-worker.ts`.
- Uncommitted or recently committed voice work (`src/lib/content/voices.ts`, settings voice picker, alternate narrator clips) must not be reverted or reformatted.
- Replays add marks, never remove them.

## Review Focus

- A hand-edited save with duplicate, out-of-range or non-numeric level marks loads without crashing and without inflating badges — Task 2 test.
- A save written before this change (no mark fields) opens the album showing stamps and numbers only — Task 2 and Task 7 tests.
- A wrong letter followed by closing and reopening the word panel still reports `firstTry: false` — Task 3 test.
- A hint press in Easy mode prevents the no-hint mark but does not consume a hint budget — Task 5 test.
- Missing sticker art (Packages 2 and 3 today) renders the empty-slot number, never a broken image icon — Task 7 test.

## File Structure

- `src/lib/storage/save.ts` — mark fields, sanitizer, mark writers, `stickerLevels`, `chapterBadges`, `newlyEarnedBadges`.
- `src/lib/storage/badges.test.ts` — badge derivation and mark sanitizer tests.
- `src/lib/game/session.svelte.ts` — per-word mistake memory (internal only).
- `src/lib/game/session.test.ts` — reopened-word regression test.
- `src/lib/content/index.ts` — `getStickerArt`.
- `src/lib/components/ChapterEmblem.svelte` — the five chapter glyphs, extracted from `ChapterTabs`.
- `src/lib/components/ChapterTabs.svelte` — consumes `ChapterEmblem`.
- `src/lib/components/LevelComplete.svelte` — sticker and badge lines.
- `src/routes/album/+page.svelte` — the album screen.
- `src/routes/+page.svelte` — fourth shelf item.
- `src/routes/levels/[level]/+page.svelte` — records marks, computes new badges.
- `messages/*.json` — twelve new keys per locale.
- `scripts/generate_stickers.py` — sticker pipeline.
- `scripts/check_build_size.mjs` — sticker counts.
- `tests/e2e/helpers.ts`, `tests/e2e/album.spec.ts`, `tests/visual/album.spec.ts`.
- `issues/09-sticker-album.md`, `issues/map.md`.

---

### Task 1: Sticker generator and Package 1 render

**Files:**

- Create: `scripts/generate_stickers.py`
- Create: `static/art/stickers/l01.webp` … `l50.webp`
- Reference: `scripts/generate_art.py` (model loader, `STYLE_TAIL`, `PACKAGES`, `atomic_replace`)

**Interfaces:**

- Produces: `/art/stickers/lNN.webp` for levels 1–50, and `/art/p2/stickers/lNN.webp`, `/art/p3/stickers/lNN.webp` when run with `--package`.

- [ ] **Step 1: Write `scripts/generate_stickers.py`**

Copy the structure of `scripts/generate_art.py` unchanged — same `ROOT`/`sys.path` preamble, `load_model`, `generate`, `atomic_replace`, `load_themes`, `--style-check/--all/--only/--force/--package` flags. Differences only:

```python
PACKAGES = {
    "p1": {"themes": ROOT / "scripts" / "themes.json", "out": ROOT / "static" / "art" / "stickers"},
    "p2": {"themes": ROOT / "scripts" / "themes.p2.json", "out": ROOT / "static" / "art" / "p2" / "stickers"},
    "p3": {"themes": ROOT / "scripts" / "themes.p3.json", "out": ROOT / "static" / "art" / "p3" / "stickers"},
}

STICKER_SUFFIX = (
    "single main object, centered, generous empty margin, plain warm cream background, "
    "no border, no frame, no shadow, die-cut sticker design"
)

STYLE = "Soft cut-paper storybook sticker of {scene}, visible layered paper edges, " + STYLE_TAIL

WIDTH = HEIGHT = 768   # generated square, downscaled to 256
```

`to_webp` converts to RGB, resizes to `(256, 256)`, saves `WEBP` at `quality=78`. Seed stays `index * 1000 + 1`.

- [ ] **Step 2: Style check**

Run: `../flux2-klein-mlx-studio/.venv/bin/python scripts/generate_stickers.py --style-check`
Expected: three candidate PNGs in `candidates/`; open them and confirm the object is centred with margin and no frame. Adjust `STICKER_SUFFIX` and repeat if a frame appears.

- [ ] **Step 3: Render Package 1**

Run: `../flux2-klein-mlx-studio/.venv/bin/python scripts/generate_stickers.py --package p1 --all`
Expected: 50 files written, one line per level. Re-runnable; existing files are skipped without `--force`.

- [ ] **Step 4: Verify count and weight**

Run: `ls static/art/stickers | wc -l && du -sh static/art/stickers && find static/art/stickers -size +20k`
Expected: `50`, under `1.5M`, and no file listed by the `find` (any file over 20 KB must be re-encoded at `quality=72`).

- [ ] **Step 5: Review the set**

Extend `scripts/contact_sheet.py` with `--kind {levels,stickers}` (default `levels`): for `stickers`, read `static/art/stickers`, use `THUMB = (120, 120)` and the same 5×10 grid, writing `candidates/contact-sheet-stickers.png`.

Run: `python3 scripts/contact_sheet.py --kind stickers`
Review all 50 for wrong subjects, text, frames or cropped objects; re-render individual levels with `--only`.

- [ ] **Step 6: Commit**

```bash
git add scripts/generate_stickers.py static/art/stickers
git commit -m "feat: generate a sticker per level for package 1"
```

---

### Task 2: Save fields, sanitizer and badge derivation

**Files:**

- Modify: `src/lib/storage/save.ts:18-26` (`LocaleProgress`), `:81-90` (`defaultLocaleProgress`), `:153-214` (`sanitizeLocale`)
- Create: `src/lib/storage/badges.test.ts`
- Test: `src/lib/storage/save.test.ts` (sanitizer cases)

**Interfaces:**

- Produces:
  - `LocaleProgress.cleanLevels: number[]`, `LocaleProgress.noHelpLevels: number[]`
  - `type ChapterBadge = 'star' | 'firsttry' | 'nohints' | 'helpfree'`
  - `const BADGE_ORDER: ChapterBadge[]`
  - `markCleanLevel(data: SaveData, locale: Locale, level: number): void`
  - `markNoHelpLevel(data: SaveData, locale: Locale, level: number): void`
  - `stickerLevels(progress: LocaleProgress): number[]`
  - `chapterBadges(progress: LocaleProgress, chapter: number): ChapterBadge[]`
  - `newlyEarnedBadges(before: ChapterBadge[], after: ChapterBadge[]): ChapterBadge[]`

- [ ] **Step 1: Write the failing tests**

In `src/lib/storage/badges.test.ts`:

```ts
import { describe, expect, it } from 'vitest';
import {
	chapterBadges,
	defaultLocaleProgress,
	defaultSave,
	markCleanLevel,
	markNoHelpLevel,
	newlyEarnedBadges,
	resetLocale,
	stickerLevels
} from './save.js';

const chapter1 = Array.from({ length: 10 }, (_, i) => i + 1);
const progressWith = (mutate: (p: ReturnType<typeof defaultLocaleProgress>) => void) => {
	const progress = defaultLocaleProgress();
	mutate(progress);
	return progress;
};

describe('stickerLevels', () => {
	it('returns one sticker per cleared level', () => {
		expect(stickerLevels(defaultLocaleProgress())).toEqual([]);
		expect(stickerLevels(progressWith((p) => (p.clearedThrough = 3)))).toEqual([1, 2, 3]);
	});
});

describe('chapterBadges', () => {
	it('awards the star from the chapter stamp alone', () => {
		expect(
			chapterBadges(
				progressWith((p) => (p.chapterStamps = [1])),
				1
			)
		).toEqual(['star']);
	});

	it('needs all ten levels for all first try', () => {
		const nine = progressWith((p) => (p.cleanLevels = chapter1.slice(0, 9)));
		expect(chapterBadges(nine, 1)).not.toContain('firsttry');
		const ten = progressWith((p) => (p.cleanLevels = chapter1));
		expect(chapterBadges(ten, 1)).toContain('firsttry');
	});

	it('awards no hints from the no-help marks', () => {
		const progress = progressWith((p) => (p.noHelpLevels = chapter1));
		expect(chapterBadges(progress, 1)).toContain('nohints');
	});

	it('awards never needed help only when both hold', () => {
		const both = progressWith((p) => {
			p.cleanLevels = chapter1;
			p.noHelpLevels = chapter1;
		});
		expect(chapterBadges(both, 1)).toEqual(['star', 'firsttry', 'nohints', 'helpfree']);
	});

	it('ignores marks from other chapters', () => {
		const progress = progressWith((p) => (p.cleanLevels = chapter1.map((n) => n + 10)));
		expect(chapterBadges(progress, 1)).not.toContain('firsttry');
	});
});

describe('newlyEarnedBadges', () => {
	it('reports only what the save added, in badge order', () => {
		expect(newlyEarnedBadges(['star'], ['star', 'firsttry'])).toEqual(['firsttry']);
		expect(newlyEarnedBadges([], ['firsttry', 'star'])).toEqual(['star', 'firsttry']);
		expect(newlyEarnedBadges(['star'], ['star'])).toEqual([]);
	});
});

describe('mark writers', () => {
	it('adds each level once and clamps out-of-range levels', () => {
		const data = defaultSave();
		markCleanLevel(data, 'en', 4);
		markCleanLevel(data, 'en', 4);
		markCleanLevel(data, 'en', 0);
		markCleanLevel(data, 'en', 51);
		expect(data.locales.en.cleanLevels).toEqual([4]);
	});

	it('records help marks separately from clean marks', () => {
		const data = defaultSave();
		markNoHelpLevel(data, 'en', 7);
		expect(data.locales.en.noHelpLevels).toEqual([7]);
		expect(data.locales.en.cleanLevels).toEqual([]);
	});

	it('clears both mark lists when the locale is reset', () => {
		const data = defaultSave();
		markCleanLevel(data, 'en', 4);
		markNoHelpLevel(data, 'en', 4);
		resetLocale(data, 'en');
		expect(data.locales.en.cleanLevels).toEqual([]);
		expect(data.locales.en.noHelpLevels).toEqual([]);
	});
});
```

Add to `src/lib/storage/save.test.ts`:

```ts
it('sanitizes level marks from a hand-edited save', () => {
	const data = loadSave(
		storage(
			JSON.stringify({
				version: 1,
				settings: {},
				locales: {
					en: {
						clearedThrough: 50,
						cleanLevels: [3, 3, 0, 51, '4', 4.5, null, 12],
						noHelpLevels: 'nope'
					}
				}
			})
		)
	);
	expect(data.locales.en.cleanLevels).toEqual([3, 12]);
	expect(data.locales.en.noHelpLevels).toEqual([]);
});

it('loads a save written before level marks existed', () => {
	const data = loadSave(
		storage(
			JSON.stringify({
				version: 1,
				settings: {},
				locales: { en: { clearedThrough: 20, chapterStamps: [1, 2] } }
			})
		)
	);
	expect(data.locales.en.cleanLevels).toEqual([]);
	expect(chapterBadges(data.locales.en, 1)).toEqual(['star']);
});
```

The `storage(initial?: string)` helper already at the top of that file takes the raw save string.

- [ ] **Step 2: Run to verify failure**

Run: `pnpm vitest run src/lib/storage/badges.test.ts src/lib/storage/save.test.ts`
Expected: FAIL — `cleanLevels` and the new functions do not exist.

- [ ] **Step 3: Implement in `src/lib/storage/save.ts`**

Add the two fields to `LocaleProgress` and `defaultLocaleProgress`. Extract a shared sanitizer and use it for both fields:

```ts
function sanitizeLevelList(value: unknown): number[] {
	if (!Array.isArray(value)) return [];
	return [
		...new Set(
			value.filter(
				(level): level is number =>
					typeof level === 'number' && Number.isInteger(level) && level >= 1 && level <= MAX_LEVEL
			)
		)
	].sort((a, b) => a - b);
}
```

Add the derivation and writers next to `markLevelComplete`:

```ts
export type ChapterBadge = 'star' | 'firsttry' | 'nohints' | 'helpfree';
export const BADGE_ORDER: ChapterBadge[] = ['star', 'firsttry', 'nohints', 'helpfree'];

export function stickerLevels(progress: LocaleProgress): number[] {
	return Array.from({ length: progress.clearedThrough }, (_, index) => index + 1);
}

function chapterLevels(chapter: number): number[] {
	const start = (chapter - 1) * 10 + 1;
	return Array.from({ length: 10 }, (_, index) => start + index);
}

export function chapterBadges(progress: LocaleProgress, chapter: number): ChapterBadge[] {
	if (!Number.isInteger(chapter) || chapter < 1 || chapter > 5) return [];
	const levels = chapterLevels(chapter);
	const clean = levels.every((level) => progress.cleanLevels.includes(level));
	const quiet = levels.every((level) => progress.noHelpLevels.includes(level));
	const badges: ChapterBadge[] = [];
	if (progress.chapterStamps.includes(chapter)) badges.push('star');
	if (clean) badges.push('firsttry');
	if (quiet) badges.push('nohints');
	if (clean && quiet) badges.push('helpfree');
	return badges;
}

export function newlyEarnedBadges(before: ChapterBadge[], after: ChapterBadge[]): ChapterBadge[] {
	return BADGE_ORDER.filter((badge) => after.includes(badge) && !before.includes(badge));
}

export function markCleanLevel(data: SaveData, locale: Locale, level: number): void {
	addLevelMark(data, locale, 'cleanLevels', level);
}

export function markNoHelpLevel(data: SaveData, locale: Locale, level: number): void {
	addLevelMark(data, locale, 'noHelpLevels', level);
}

function addLevelMark(
	data: SaveData,
	locale: Locale,
	key: 'cleanLevels' | 'noHelpLevels',
	level: number
): void {
	if (!Number.isInteger(level) || level < 1 || level > MAX_LEVEL) return;
	const marks = data.locales[locale][key];
	if (marks.includes(level)) return;
	data.locales[locale][key] = [...marks, level].sort((a, b) => a - b);
}
```

- [ ] **Step 4: Run the tests**

Run: `pnpm vitest run src/lib/storage`
Expected: PASS, including the two pre-existing sanitizer cases.

- [ ] **Step 5: Commit**

```bash
git add src/lib/storage/save.ts src/lib/storage/badges.test.ts src/lib/storage/save.test.ts
git commit -m "feat: record clean and no-help level marks"
```

---

### Task 3: Per-word mistake memory in the session

**Files:**

- Modify: `src/lib/game/session.svelte.ts:79`, `:132-155` (`openBucket`), `:166-198` (`place`), `:228-242` (`reset`)
- Test: `src/lib/game/session.test.ts`

**Interfaces:**

- Consumes: nothing new.
- Produces: `onWordComplete(level, wordIndex, firstTry)` reports `false` for a word that had any wrong placement in this session, even across `closeWord()`.

- [ ] **Step 1: Write the failing test**

```ts
it('remembers a mistake after the word panel is closed and reopened', () => {
	const complete = vi.fn();
	const session = createLevelSession(1, 'en', { onWordComplete: complete });

	session.openBucket(0);
	const gap = session.word!.spec.gaps[0];
	const needed = session.word!.spec.word[gap];
	const wrong = session.word!.remaining.find((tile) => tile.letter !== needed)!;
	session.place(wrong.id, gap);
	session.closeWord();

	session.openBucket(0);
	solveCurrentWord(session); // the helper already at the top of this file

	expect(complete).toHaveBeenCalledWith(1, 0, false);
});
```

- [ ] **Step 2: Run it**

Run: `pnpm vitest run src/lib/game/session.test.ts`
Expected: FAIL — `firstTry` is `true` because the flag was cleared on reopen.

- [ ] **Step 3: Implement**

Replace the single boolean with a per-word set:

```ts
const mistakesByWord = new Set<number>();
```

In `place`, on a non-`placed` outcome: `mistakesByWord.add(index);`
In `openBucket`, remove the `mistakesThisWord = false` reset.
In `closeWord`, remove both `mistakesThisWord` lines; keep the rest.
On completion: `options.onWordComplete?.(level, index, !mistakesByWord.has(index));`
In `reset()`, clear the set.

- [ ] **Step 4: Run the suite**

Run: `pnpm vitest run src/lib/game`
Expected: PASS. The existing "reports first try" tests must still pass unchanged.

- [ ] **Step 5: Commit**

```bash
git add src/lib/game/session.svelte.ts src/lib/game/session.test.ts
git commit -m "fix: keep a word's mistake when its panel is reopened"
```

---

### Task 4: Album message keys in five locales

**Files:**

- Modify: `messages/ro.json`, `messages/it.json`, `messages/en.json`, `messages/de.json`, `messages/ru.json`

**Interfaces:**

- Produces: `m.album()`, `m.album_progress({ done, total })`, `m.sticker_aria({ theme, n })`, `m.sticker_empty({ n })`, `m.badge_star()`, `m.badge_firsttry()`, `m.badge_nohints()`, `m.badge_helpfree()`, `m.badge_not_yet()`, `m.sticker_new()`, `m.badges_new()`.

- [ ] **Step 1: Add all eleven keys to `messages/en.json`**

```json
"album": "Sticker album",
"album_progress": "{done} of {total} stickers",
"sticker_aria": "Sticker for {theme}, level {n}",
"sticker_empty": "Level {n}, empty",
"badge_star": "Chapter complete",
"badge_firsttry": "All first try",
"badge_nohints": "No hints",
"badge_helpfree": "Never needed help",
"badge_not_yet": "not yet",
"sticker_new": "New sticker",
"badges_new": "New badge"
```

- [ ] **Step 2: Translate into the other four locales**

Romanian, Italian, German and Russian, matching the tone rules: no exclamation marks, "not yet" rather than "locked". Keep the placeholders `{done}`, `{total}`, `{theme}`, `{n}` byte-identical.

- [ ] **Step 3: Regenerate and type-check**

Run: `pnpm prepare && pnpm check`
Expected: 0 errors. A missing key in any locale fails here.

- [ ] **Step 4: Commit**

```bash
git add messages
git commit -m "feat: add album and badge copy in five languages"
```

---

### Task 5: Record marks on level completion

**Files:**

- Modify: `src/routes/levels/[level]/+page.svelte:82-115` (session creation and callbacks)
- Modify: `src/lib/content/index.ts` (add `getStickerArt`)
- Modify: `tests/e2e/helpers.ts` (`SeedOptions` gains the two arrays)
- Test: `tests/e2e/album.spec.ts` (first case, data only)

**Interfaces:**

- Consumes: `markCleanLevel`, `markNoHelpLevel`, `chapterBadges`, `newlyEarnedBadges` from Task 2.
- Produces: after a clean, hint-free level completes, `localStorage['letter-buckets-save']` contains that level in `cleanLevels` and `noHelpLevels`; the page holds `earnedBadges: ChapterBadge[]` for Task 6.

- [ ] **Step 1: Extend the e2e seed helper**

Add to `SeedOptions` and the written progress object:

```ts
cleanLevels?: number[];
noHelpLevels?: number[];
```

- [ ] **Step 2: Write the failing e2e test**

In `tests/e2e/album.spec.ts`:

```ts
test('a clean level is recorded as clean and hint-free', async ({ page }) => {
	await seedSave(page, { locale: 'en', clearedThrough: 2, mode: 'easy' });
	await page.goto('/en/levels/3');
	await solveLevel(page);
	const progress = await page.evaluate(
		() => JSON.parse(localStorage.getItem('letter-buckets-save')!).locales.en
	);
	expect(progress.cleanLevels).toContain(3);
	expect(progress.noHelpLevels).toContain(3);
});
```

`solveLevel` already exists in `tests/e2e/helpers.ts` and closes each word panel.

- [ ] **Step 3: Run it**

Run: `pnpm build && pnpm exec playwright test tests/e2e/album.spec.ts --project=chromium`
Expected: FAIL — both arrays are empty.

- [ ] **Step 4: Implement**

In `src/lib/content/index.ts`:

```ts
export function getStickerArt(level: number, packageId: PackageId = 'p1'): string {
	const folder =
		packageId === 'p3'
			? '/art/p3/stickers'
			: packageId === 'p2'
				? '/art/p2/stickers'
				: '/art/stickers';
	return `${folder}/l${String(level).padStart(2, '0')}.webp`;
}
```

In the level page, above `createLevelSession`:

```ts
let hintedThisLevel = false;
const firstTryByWord = new Map<number, boolean>();
let earnedBadges = $state<ChapterBadge[]>([]);
let badgesBefore: ChapterBadge[] = [];

const chapter = $derived(chapterForLevel(paramLevel));
```

After `data = loadSave(…)` and before the session is created, set `badgesBefore = chapterBadges(data.locales[locale], chapter)`. In `onWordComplete` store `firstTryByWord.set(wordIndex, firstTry)` before `markWordComplete`. In `onHintUsed` set `hintedThisLevel = true`. In `onLevelComplete`, after the existing save and SFX:

```ts
if ([0, 1, 2].every((index) => firstTryByWord.get(index) === true)) {
	markCleanLevel(data, locale, paramLevel);
}
if (!hintedThisLevel) markNoHelpLevel(data, locale, paramLevel);
persistPackage(data);
earnedBadges = newlyEarnedBadges(badgesBefore, chapterBadges(data.locales[locale], chapter));
```

`playAgain` must reset `hintedThisLevel`, clear `firstTryByWord`, set `earnedBadges = []`, and recompute `badgesBefore` after `resetLevelWords` + `persistPackage`.

- [ ] **Step 5: Verify**

Run: `pnpm build && pnpm exec playwright test tests/e2e/album.spec.ts --project=chromium`
Expected: PASS. Then run `pnpm vitest run src/lib` to confirm nothing else regressed.

- [ ] **Step 6: Commit**

```bash
git add src/routes/levels src/lib/content/index.ts tests/e2e
git commit -m "feat: record clean and hint-free level marks on completion"
```

---

### Task 6: Sticker and badges on the level-complete card

**Files:**

- Modify: `src/lib/components/LevelComplete.svelte`
- Modify: `src/routes/levels/[level]/+page.svelte` (pass props)
- Test: `tests/e2e/album.spec.ts`

**Interfaces:**

- Consumes: `earnedBadges` and `getStickerArt` from Task 5.
- Produces: `<LevelComplete {session} sticker={getStickerArt(level, session.packageId)} badges={earnedBadges} … />`.

- [ ] **Step 1: Write the failing e2e test**

```ts
test('finishing a chapter shows the sticker and the new badges', async ({ page }) => {
	await seedSave(page, {
		locale: 'en',
		clearedThrough: 9,
		levelWords: {},
		cleanLevels: [1, 2, 3, 4, 5, 6, 7, 8, 9],
		noHelpLevels: [1, 2, 3, 4, 5, 6, 7, 8, 9]
	});
	await page.goto('/en/levels/10');
	await solveLevel(page);
	await expect(page.locator('.complete .sticker')).toBeVisible();
	await expect(page.locator('.complete .badge')).toHaveCount(4);
	await expect(page.locator('.complete')).toContainText('Never needed help');
});
```

- [ ] **Step 2: Run it**

Run: `pnpm exec playwright test tests/e2e/album.spec.ts --project=chromium`
Expected: FAIL — no `.sticker` inside `.complete`.

- [ ] **Step 3: Implement**

Add `sticker?: string` and `badges?: ChapterBadge[]` to `Props`. Inside the card, above the word list:

```svelte
{#if sticker}
	<img class="sticker" src={sticker} alt={m.sticker_new()} />
{/if}
```

and under it, with a local label map rather than a dynamic `m[...]` lookup, because Paraglide exports one function per key:

```svelte
{#if badges?.length}
	<ul class="badges" aria-label={m.badges_new()}>
		{#each badges as badge (badge)}
			<li class="badge">{badgeLabel(badge)}</li>
		{/each}
	</ul>
{/if}
```

```ts
function badgeLabel(badge: ChapterBadge): string {
	const labels = {
		star: m.badge_star,
		firsttry: m.badge_firsttry,
		nohints: m.badge_nohints,
		helpfree: m.badge_helpfree
	} as const;
	return labels[badge]();
}
```

Style `.sticker` at 96 px square, `border-radius: 18px`, white 3 px edge and the shared `--lb-shadow-1`. Badges are pill chips using `--lb-gold`, `--lb-leaf`, `--lb-berry` and `--lb-ink` in `BADGE_ORDER`. Use the existing `--lb-ease-overshoot` entrance, nothing longer than the card already animates.

- [ ] **Step 4: Verify**

Run: `pnpm build && pnpm exec playwright test tests/e2e/album.spec.ts tests/e2e/complete.spec.ts --project=chromium`
Expected: PASS.

- [ ] **Step 5: Commit**

```bash
git add src/lib/components/LevelComplete.svelte src/routes/levels tests/e2e/album.spec.ts
git commit -m "feat: show the new sticker and badges when a level ends"
```

---

### Task 7: The album screen

**Files:**

- Create: `src/lib/components/ChapterEmblem.svelte`
- Modify: `src/lib/components/ChapterTabs.svelte` (use the emblem)
- Create: `src/routes/album/+page.svelte`
- Test: `tests/e2e/album.spec.ts`, `tests/visual/album.spec.ts`

**Interfaces:**

- Consumes: `stickerLevels`, `chapterBadges`, `getStickerArt`.
- Produces: route `/album`; `.spread`, `.sticker`, `.slot.empty`, `.chapter-sticker.earned`, `.badge.earned`.

- [ ] **Step 1: Extract the chapter glyphs**

Create `ChapterEmblem.svelte` with `Props { icon: 'home' | 'farm' | 'town' | 'nature' | 'world'; class?: string }`, moving the five inline `<svg>` blocks out of `ChapterTabs.svelte` unchanged. `ChapterTabs` renders `<ChapterEmblem {chapter.icon} />` inside its existing `.emblem` span. No visual change: the existing map screens must still pass their snapshots.

- [ ] **Step 2: Write the failing tests**

```ts
test('the album shows a sticker per cleared level and a number for the rest', async ({ page }) => {
	await seedSave(page, { locale: 'en', clearedThrough: 8, chapterStamps: [] });
	await page.goto('/en/album');
	await expect(page.locator('.sticker')).toHaveCount(8);
	await expect(page.locator('.slot.empty')).toHaveCount(2);
	await expect(page.locator('.slot.empty').first()).toHaveText('9');
});

test('a missing sticker image falls back to the numbered slot', async ({ page }) => {
	await seedSave(page, {
		locale: 'en',
		clearedThrough: 50,
		chapterStamps: [1, 2, 3, 4, 5],
		activePackage: 'p2',
		packageId: 'p2',
		clearedThroughP2: 1
	});
	await page.goto('/en/album');
	await expect(page.locator('.sticker.broken')).toHaveCount(1);
	await expect(page.locator('.slot.empty').first()).toBeVisible();
});
```

Extend `SeedOptions` with `activePackage?: 'p1' | 'p2' | 'p3'`, `packageId?: 'p1' | 'p2' | 'p3'` and `clearedThroughP2?: number`; write the second save key when `packageId === 'p2'`, and set `settings.activePackage`.

```ts
test('the chapter sticker turns gold when the chapter is finished', async ({ page }) => {
	await seedSave(page, { locale: 'en', clearedThrough: 10, chapterStamps: [1] });
	await page.goto('/en/album');
	await expect(page.locator('.chapter-sticker').first()).toHaveClass(/earned/);
});
```

Visual: `tests/visual/album.spec.ts` snapshots `/en/album` with `clearedThrough: 8` in all five locales, mirroring `tests/visual/app.spec.ts`.

- [ ] **Step 3: Run to verify failure**

Run: `pnpm build && pnpm exec playwright test tests/e2e/album.spec.ts --project=chromium`
Expected: FAIL — `/album` 404s.

- [ ] **Step 4: Implement the route**

Page shell mirrors `src/routes/progress/+page.svelte`: `onMount` sets `locale = getLocale()`, `packageId = resolveActivePackage(localStorage, locale)`, `data = loadSave(localStorage, packageId)`. Derived:

```ts
const progress = $derived(data?.locales[locale] ?? null);
const stickers = $derived(progress ? stickerLevels(progress) : []);
const currentChapter = $derived(
	chapterForLevel(Math.min(MAX_LEVEL, (progress?.clearedThrough ?? 0) + 1))
);
```

Render five `.spread` sections inside a horizontal `scroll-snap-type: x mandatory` track, each with `data-chapter={n}`, a `.chapter-sticker` carrying `ChapterEmblem` and `class:earned`, a 5×2 grid, and the four-badge row. For each level 1–50: if included in `stickers`, render `<button class="sticker">` with `<img src={getStickerArt(level, packageId)} alt={m.sticker_aria({ theme, n: level })} onerror={…}>`; on error add `.broken` and render the number instead. Otherwise render `<span class="slot empty">{level}</span>` with `aria-label={m.sticker_empty({ n: level })}`.

The header shows `m.album()` and `m.album_progress({ done: stickers.length, total: 50 })`. Dots are buttons that scroll the track to a spread, with `aria-current` on the active one.

Accessibility requirements for this screen: every sticker button is at least 44×44 px (use `gap`, never padding, to keep the grid tight); the scroll-snap track gets `tabindex="0"` and a visible focus ring; the spread headings are `<h2>` so the page outlines as spread → chapter name; the badge row is a `<ul>` with real text, never colour alone.

- [ ] **Step 5: Verify**

Run: `pnpm build && pnpm exec playwright test tests/e2e/album.spec.ts tests/e2e/map.spec.ts tests/e2e/axe.spec.ts --project=chromium`
Expected: PASS with no axe violations on `/album` (add the route to the axe spec's list if it enumerates routes).
Then: `pnpm exec playwright test tests/visual --update-snapshots --project=chromium` for the new album snapshots, and re-run without `--update-snapshots`.
Expected: PASS; the map screenshots are unchanged by the emblem extraction.

- [ ] **Step 6: Commit**

```bash
git add src/lib/components src/routes/album tests
git commit -m "feat: add the sticker album screen"
```

---

### Task 8: Fourth shelf item on the home screen

**Files:**

- Modify: `src/routes/+page.svelte:223-270` (shelf markup), `:516-555` (shelf styles)
- Test: `tests/e2e/album.spec.ts`, `tests/visual/app.spec.ts`

**Interfaces:**

- Consumes: `stickerLevels` for the caption count.

- [ ] **Step 1: Write the failing e2e test**

```ts
test('the album is one tap from the home screen', async ({ page }) => {
	await seedSave(page, { locale: 'en', clearedThrough: 12 });
	await page.goto('/en/');
	await page.getByRole('link', { name: /Sticker album/ }).click();
	await expect(page).toHaveURL(/\/en\/album$/);
	await expect(page.locator('.sticker')).toHaveCount(12);
});
```

- [ ] **Step 2: Run it**

Run: `pnpm exec playwright test tests/e2e/album.spec.ts --project=chromium`
Expected: FAIL — no link.

- [ ] **Step 3: Implement**

Insert `<a href={localizeHref('/album')}>` between Words and Progress with a sticker icon (rounded square with a folded corner), the label `m.album()`, and `m.album_progress({ done: stickers, total: 50 })` as its small caption. Change `.shelf` to `grid-template-columns: repeat(4, minmax(0, 1fr))` and add, inside a `@media (max-width: 359px)` block, `.shelf small { display: none }`.

- [ ] **Step 4: Verify and refresh snapshots**

Run: `pnpm build && pnpm exec playwright test tests/e2e/album.spec.ts --project=chromium`
Then: `pnpm exec playwright test tests/visual --update-snapshots --project=chromium`, inspect the new home snapshots for the five locales, then re-run without the flag.
Expected: four items fit on 390 px with no wrapping.

- [ ] **Step 5: Commit**

```bash
git add src/routes/+page.svelte tests
git commit -m "feat: put the album on the home shelf"
```

---

### Task 9: Cover stickers in the build checks

**Files:**

- Modify: `scripts/check_build_size.mjs:33-50`, `:58-90`

**Interfaces:**

- Produces: a `stickers:` line in the report and a hard failure when Package 1's set is incomplete.

- [ ] **Step 1: Add the count and the assertion**

```js
const stickers = files.filter((file) => /\/art\/stickers\/l\d{2}\.webp$/.test(file));
const packageStickers = files.filter((file) => /\/art\/p[23]\/stickers\/l\d{2}\.webp$/.test(file));
```

Log both next to `package levels`, and fail:

```js
if (stickers.length !== 50) {
	console.error(`expected 50 package 1 stickers, found ${stickers.length}`);
	process.exit(1);
}
```

Package 2 and 3 counts are logged, not asserted, until their sets are generated.

- [ ] **Step 2: Verify**

Run: `pnpm build && node scripts/check_build_size.mjs`
Expected: `stickers: 50`, `size budget OK`.

- [ ] **Step 3: Commit**

```bash
git add scripts/check_build_size.mjs
git commit -m "test: assert the package 1 sticker set is complete"
```

---

### Task 10: Full verification and the ticket

**Files:**

- Create: `issues/09-sticker-album.md`
- Modify: `issues/map.md`

- [ ] **Step 1: Run everything**

```bash
pnpm lint
pnpm check
pnpm test
pnpm build
node scripts/check_build_size.mjs
pnpm exec playwright test tests/e2e --project=chromium --project=mobile-chromium
pnpm exec playwright test tests/visual --project=chromium
```

Expected: lint clean, 0 type errors, all unit tests pass, budget OK, all e2e pass on both projects, snapshots unchanged.

- [ ] **Step 2: Walk the album by hand**

Load a save with `clearedThrough: 8`, open `/album`, confirm: eight stickers, two numbered slots, chapter sticker blank. Complete level 9 with a wrong letter once and then a hint, finish it, reopen the album: the sticker appears, no badges turn on. Then replay level 9 cleanly and finish the chapter: the chapter sticker turns gold and the badge row reflects the marks.

- [ ] **Step 3: Write the ticket**

`issues/09-sticker-album.md` with `**Status:** done`, the checklist above as accepted items, and a note that Package 2 and 3 stickers run with `scripts/generate_stickers.py --package p2|p3 --all`. Add it to `issues/map.md` under tickets.

- [ ] **Step 4: Commit**

```bash
git add issues
git commit -m "docs: close the sticker album ticket"
```
