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

const chapter1 = Array.from({ length: 10 }, (_, index) => index + 1);

function progressWith(mutate: (progress: ReturnType<typeof defaultLocaleProgress>) => void) {
	const progress = defaultLocaleProgress();
	mutate(progress);
	return progress;
}

describe('stickerLevels', () => {
	it('returns no stickers for a fresh save', () => {
		expect(stickerLevels(defaultLocaleProgress())).toEqual([]);
	});

	it('returns one sticker per cleared level', () => {
		expect(stickerLevels(progressWith((progress) => (progress.clearedThrough = 3)))).toEqual([
			1, 2, 3
		]);
	});

	it('caps the album at fifty stickers', () => {
		expect(stickerLevels(progressWith((progress) => (progress.clearedThrough = 50)))).toHaveLength(
			50
		);
	});
});

describe('chapterBadges', () => {
	it('awards the star from the chapter stamp alone', () => {
		expect(
			chapterBadges(
				progressWith((progress) => (progress.chapterStamps = [1])),
				1
			)
		).toEqual(['star']);
	});

	it('needs all ten levels for all first try', () => {
		const nine = progressWith((progress) => (progress.cleanLevels = chapter1.slice(0, 9)));
		expect(chapterBadges(nine, 1)).not.toContain('firsttry');

		const ten = progressWith((progress) => (progress.cleanLevels = chapter1));
		expect(chapterBadges(ten, 1)).toContain('firsttry');
	});

	it('awards no hints from the no-help marks', () => {
		const progress = progressWith((value) => (value.noHelpLevels = chapter1));
		expect(chapterBadges(progress, 1)).toContain('nohints');
	});

	it('awards never needed help only when both hold', () => {
		const both = progressWith((progress) => {
			progress.chapterStamps = [1];
			progress.cleanLevels = chapter1;
			progress.noHelpLevels = chapter1;
		});
		expect(chapterBadges(both, 1)).toEqual(['star', 'firsttry', 'nohints', 'helpfree']);
	});

	it('ignores marks that belong to another chapter', () => {
		const progress = progressWith((value) => (value.cleanLevels = chapter1.map((n) => n + 10)));
		expect(chapterBadges(progress, 1)).not.toContain('firsttry');
	});

	it('rejects chapter numbers outside one to five', () => {
		expect(chapterBadges(defaultLocaleProgress(), 0)).toEqual([]);
		expect(chapterBadges(defaultLocaleProgress(), 6)).toEqual([]);
	});
});

describe('newlyEarnedBadges', () => {
	it('reports only what the save added', () => {
		expect(newlyEarnedBadges(['star'], ['star', 'firsttry'])).toEqual(['firsttry']);
		expect(newlyEarnedBadges(['star'], ['star'])).toEqual([]);
	});

	it('reports additions in badge order', () => {
		expect(newlyEarnedBadges([], ['firsttry', 'star'])).toEqual(['star', 'firsttry']);
	});
});

describe('level marks', () => {
	it('adds each level once and ignores out-of-range levels', () => {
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

	it('keeps marks sorted', () => {
		const data = defaultSave();
		markCleanLevel(data, 'en', 9);
		markCleanLevel(data, 'en', 2);
		expect(data.locales.en.cleanLevels).toEqual([2, 9]);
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
