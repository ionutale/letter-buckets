import { describe, expect, it } from 'vitest';
import { PACKAGE_IDS, CHAPTER_NAMES } from './chapters.js';
import { LOCALES, type Locale, type PackageId } from './schema.js';

describe('chapter names', () => {
	it('every world has five non-empty chapter names in five languages', () => {
		const packages: PackageId[] = ['p1', 'p2', 'p3'];
		const locales: Locale[] = ['en', 'it', 'ro', 'de', 'ru'];
		for (const pkg of packages) {
			for (const locale of locales) {
				expect(CHAPTER_NAMES[pkg][locale]).toHaveLength(5);
				expect(CHAPTER_NAMES[pkg][locale].every((name) => name.trim().length > 0)).toBe(true);
			}
		}
	});

	it('covers every package and locale the schema knows', () => {
		expect([...PACKAGE_IDS]).toEqual(['p1', 'p2', 'p3']);
		for (const pkg of PACKAGE_IDS) {
			for (const locale of LOCALES) {
				expect(CHAPTER_NAMES[pkg][locale]).toHaveLength(5);
			}
		}
	});
});
