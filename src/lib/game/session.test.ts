import { describe, expect, it, vi } from 'vitest';
import type { LevelSession } from './session.svelte.js';
import { createLevelSession } from './session.svelte.js';
import { defaultLocaleProgress } from '../storage/save.js';
import { isComplete } from './puzzle.js';

function solveCurrentWord(session: LevelSession): void {
	let guard = 0;
	while (session.word && !isComplete(session.word) && guard++ < 12) {
		const gap = session.word.spec.gaps.find((slot) => !(slot in session.word!.placed));
		if (gap === undefined) break;
		const letter = session.word.spec.word[gap];
		const tile = session.word.remaining.find((entry) => entry.letter === letter);
		if (!tile) break;
		session.place(tile.id, gap);
	}
}

describe('level session', () => {
	it('starts with three closed buckets', () => {
		const session = createLevelSession(1, 'en');
		expect(session.buckets.map((bucket) => bucket.status)).toEqual(['closed', 'closed', 'closed']);
		expect(session.openIndex).toBeNull();
		expect(session.complete).toBe(false);
	});

	it('opens a bucket into a word puzzle', () => {
		const session = createLevelSession(1, 'en');
		session.openBucket(0);
		expect(session.openIndex).toBe(0);
		expect(session.word?.spec.word).toBe('CAT');
	});

	it('marks a bucket done and calls onWordComplete after the word', () => {
		const words: number[] = [];
		const session = createLevelSession(1, 'en', {
			onWordComplete: (_level, wordIndex) => words.push(wordIndex)
		});
		session.openBucket(0);
		solveCurrentWord(session);
		expect(session.buckets[0].status).toBe('done');
		expect(session.buckets[0].word).toBe('CAT');
		expect(words).toEqual([0]);
		expect(session.complete).toBe(false);
	});

	it('completes the level after all three words', () => {
		const words: number[] = [];
		const levels: number[] = [];
		const session = createLevelSession(1, 'en', {
			onWordComplete: (_level, wordIndex) => words.push(wordIndex),
			onLevelComplete: (level) => levels.push(level)
		});
		for (const index of [0, 1, 2]) {
			session.openBucket(index);
			solveCurrentWord(session);
			session.closeWord();
		}
		expect(session.buckets.every((bucket) => bucket.status === 'done')).toBe(true);
		expect(session.complete).toBe(true);
		expect(words).toEqual([0, 1, 2]);
		expect(levels).toEqual([1]);
	});

	it('restores completed buckets from saved progress', () => {
		const session = createLevelSession(1, 'en', {
			progress: {
				...defaultLocaleProgress(),
				levelWords: { 1: [0, 1] },
				unlocked: {}
			}
		});
		expect(session.buckets.map((bucket) => bucket.status)).toEqual(['done', 'done', 'closed']);
		expect(session.buckets[0].word).toBe('CAT');
	});

	it('opens a completed bucket for review', () => {
		const session = createLevelSession(1, 'en', {
			progress: {
				...defaultLocaleProgress(),
				levelWords: { 1: [0] },
				unlocked: {}
			}
		});
		session.openBucket(0);
		expect(session.openIndex).toBe(0);
		expect(session.word && isComplete(session.word)).toBe(true);
	});

	it('reset clears the in-memory level only', () => {
		const session = createLevelSession(1, 'en');
		session.openBucket(0);
		solveCurrentWord(session);
		session.closeWord();
		session.reset();
		expect(session.buckets.map((bucket) => bucket.status)).toEqual(['closed', 'closed', 'closed']);
		expect(session.complete).toBe(false);
	});

	it('does not call onWordComplete twice for the same word', () => {
		const words: number[] = [];
		const session = createLevelSession(1, 'en', {
			onWordComplete: (_level, wordIndex) => words.push(wordIndex)
		});
		session.openBucket(0);
		solveCurrentWord(session);
		session.openBucket(0);
		solveCurrentWord(session);
		expect(words).toEqual([0]);
	});

	it('walks the hint chain and auto-places only one letter', () => {
		const session = createLevelSession(25, 'en');
		session.openBucket(0);

		session.hint();
		expect(session.lastHint?.kind).toBe('pulse-slot');
		expect(session.hintStep).toBe(1);

		session.hint();
		expect(session.lastHint?.kind).toBe('pulse-tile');
		expect(session.hintStep).toBe(2);

		session.hint();
		expect(session.lastHint?.kind).toBe('auto-place');
		expect(session.hintStep).toBe(3);
		expect(Object.keys(session.word?.placed ?? {})).toHaveLength(1);

		// A deliberate hint press is an interaction, so it reopens the chain
		// with a pulse rather than placing another letter.
		session.hint();
		expect(session.lastHint?.kind).toBe('pulse-slot');
		expect(Object.keys(session.word?.placed ?? {})).toHaveLength(1);

		session.noteInteraction();
		expect(session.hintStep).toBe(0);
		session.hint();
		expect(session.lastHint?.kind).toBe('pulse-slot');
	});

	it('does not auto-place twice without a new interaction', () => {
		const session = createLevelSession(25, 'en');
		session.openBucket(0);
		session.hint();
		session.hint();
		session.hint();
		const placed = Object.keys(session.word?.placed ?? {}).length;
		session.hint();
		session.hint();
		expect(Object.keys(session.word?.placed ?? {}).length).toBe(placed);
	});
});

describe('metrics and hint callbacks', () => {
	it('reports attempts and whether the word was solved first try', () => {
		const attempts: boolean[] = [];
		const firstTry: boolean[] = [];
		const session = createLevelSession(5, 'en', {
			onAttempt: (_level, _wordIndex, correct) => attempts.push(correct),
			onWordComplete: (_level, _wordIndex, clean) => firstTry.push(clean)
		});
		session.openBucket(0);
		const gaps = session.word!.spec.gaps;
		const wrongTile = session.word!.remaining.find(
			(tile) => tile.letter === session.word!.spec.word[gaps[1]]
		)!;
		session.place(wrongTile.id, gaps[0]);
		solveCurrentWord(session);

		expect(attempts[0]).toBe(false);
		expect(attempts.some((value) => value)).toBe(true);
		expect(firstTry).toEqual([false]);
	});

	it('tracks first-try per word, not per level', () => {
		const firstTry: boolean[] = [];
		const session = createLevelSession(5, 'en', {
			onWordComplete: (_level, _wordIndex, clean) => firstTry.push(clean)
		});

		session.openBucket(0);
		const gaps = session.word!.spec.gaps;
		const wrongTile = session.word!.remaining.find(
			(tile) => tile.letter === session.word!.spec.word[gaps[1]]
		)!;
		session.place(wrongTile.id, gaps[0]);
		solveCurrentWord(session);
		session.closeWord();

		session.openBucket(1);
		solveCurrentWord(session);

		expect(firstTry).toEqual([false, true]);
	});

	it('blocks manual hints when the budget is empty and spends only when allowed', () => {
		let allowed = true;
		let used = 0;
		const session = createLevelSession(1, 'en', {
			canHint: () => allowed,
			onHintUsed: () => used++
		});
		session.openBucket(0);
		session.hint();
		expect(used).toBe(1);
		allowed = false;
		session.hint();
		expect(used).toBe(1);
	});

	it('spends one hint per manual press, not one per three-step chain', () => {
		let used = 0;
		const session = createLevelSession(25, 'en', { onHintUsed: () => used++ });
		session.openBucket(0);
		for (let press = 0; press < 4; press++) session.hint();
		expect(used).toBe(4);
	});

	it('neither spends nor advances the chain when the reserve is empty', () => {
		let used = 0;
		const session = createLevelSession(25, 'en', {
			canHint: () => false,
			onHintUsed: () => used++
		});
		session.openBucket(0);
		session.hint();
		expect(used).toBe(0);
		expect(session.hintStep).toBe(0);
		expect(session.lastHint).toBeNull();
	});
});

describe('first-try reporting', () => {
	it('remembers a mistake after the word panel is closed and reopened', () => {
		const complete = vi.fn();
		const session = createLevelSession(1, 'en', { onWordComplete: complete });

		session.openBucket(0);
		const spec = session.word!.spec;
		const gap = spec.gaps.find((slot) =>
			session.word!.remaining.some((tile) => tile.letter !== spec.word[slot])
		)!;
		const wrong = session.word!.remaining.find((tile) => tile.letter !== spec.word[gap])!;
		session.place(wrong.id, gap);
		session.closeWord();

		session.openBucket(0);
		solveCurrentWord(session);

		expect(complete).toHaveBeenCalledWith(1, 0, false);
	});
});

describe('hint ordering', () => {
	it('reports the hint press before the word it completes', () => {
		const events: string[] = [];
		const session = createLevelSession(1, 'en', {
			onHintUsed: () => events.push('hint'),
			onWordComplete: () => events.push('word')
		});
		session.openBucket(0);

		while (!isComplete(session.word!)) {
			const open = session.word!.spec.gaps.filter((slot) => !(slot in session.word!.placed));
			if (open.length <= 1) break;
			const slot = open[0];
			const letter = session.word!.spec.word[slot];
			const tile = session.word!.remaining.find((entry) => entry.letter === letter)!;
			session.place(tile.id, slot);
		}

		session.hint();
		session.hint();
		session.hint();

		expect(events).toHaveLength(4);
		expect(events.slice(-2)).toEqual(['hint', 'word']);
	});
});
