import { expect, test } from '@playwright/test';
import { seedSave, solveLevel } from './helpers.js';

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
