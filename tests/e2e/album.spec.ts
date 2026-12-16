import { expect, test, type Page } from '@playwright/test';
import { seedSave, solveLevel, solveOpenWord } from './helpers.js';

// 1x1 transparent PNG: the sticker tests must not depend on the GPU render.
const PIXEL =
	'iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAYAAAAfFcSJAAAADUlEQVR42mP8z8BQDwAEhQGAhKmMIQAAAABJRU5ErkJggg==';

async function stubStickers(page: Page): Promise<void> {
	await page.route(/\/art\/(p[23]\/)?stickers\/l\d{2}\.webp$/, (route) =>
		route.fulfill({ status: 200, contentType: 'image/png', body: Buffer.from(PIXEL, 'base64') })
	);
}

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

test('finishing a chapter shows the sticker and the new badges', async ({ page }) => {
	await seedSave(page, {
		locale: 'en',
		clearedThrough: 9,
		cleanLevels: [1, 2, 3, 4, 5, 6, 7, 8, 9],
		noHelpLevels: [1, 2, 3, 4, 5, 6, 7, 8, 9]
	});
	await stubStickers(page);
	await page.goto('/en/levels/10');
	await solveLevel(page);
	await expect(page.locator('.complete .sticker')).toBeVisible();
	await expect(page.locator('.complete .badge')).toHaveCount(4);
	await expect(page.locator('.complete')).toContainText('Never needed help');
});

test('the album shows a sticker per cleared level and a number for the rest', async ({ page }) => {
	await stubStickers(page);
	await seedSave(page, { locale: 'en', clearedThrough: 8 });
	await page.goto('/en/album');
	const first = page.locator('.spread[data-chapter="1"]');
	await expect(first.locator('.sticker')).toHaveCount(8);
	await expect(first.locator('.slot.empty')).toHaveCount(2);
	await expect(first.locator('.slot.empty').first()).toHaveText('9');
});

test('a missing sticker image falls back to its numbered slot', async ({ page }) => {
	// Every package ships its sticker art now; force the missing-image path.
	await page.route(/\/art\/p2\/stickers\/l01\.webp$/, (route) =>
		route.fulfill({ status: 404, body: '' })
	);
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
	await expect(page.locator('.spread[data-chapter="1"] .slot.empty')).toHaveCount(9);
});

test('the chapter sticker turns gold when the chapter is finished', async ({ page }) => {
	await stubStickers(page);
	await seedSave(page, { locale: 'en', clearedThrough: 10, chapterStamps: [1] });
	await page.goto('/en/album');
	await expect(page.locator('.chapter-sticker').first()).toHaveClass(/earned/);
});

test('the album is one tap from the home screen', async ({ page }) => {
	await stubStickers(page);
	await seedSave(page, { locale: 'en', clearedThrough: 12 });
	await page.goto('/en/');
	await page.getByRole('link', { name: /Sticker album/ }).click();
	await expect(page).toHaveURL(/\/en\/album$/);
	await expect(page.locator('.sticker')).toHaveCount(12);
});

test('a hint on one level does not follow the child to the next', async ({ page }) => {
	await stubStickers(page);
	await seedSave(page, { locale: 'en', clearedThrough: 4, mode: 'easy' });
	await page.goto('/en/levels/5');
	await page.getByRole('button', { name: /open word 1/i }).click();
	await page.getByRole('button', { name: 'Hint', exact: true }).click();
	await solveOpenWord(page);
	for (const word of [2, 3]) {
		await page.getByRole('button', { name: new RegExp(`open word ${word}`, 'i') }).click();
		await solveOpenWord(page);
	}
	await page.getByRole('button', { name: 'Next level' }).click();
	await expect(page).toHaveURL(/\/en\/levels\/6$/);
	await solveLevel(page);

	const progress = await page.evaluate(
		() => JSON.parse(localStorage.getItem('letter-buckets-save')!).locales.en
	);
	expect(progress.cleanLevels).toContain(6);
	expect(progress.noHelpLevels).toContain(6);
	expect(progress.noHelpLevels).not.toContain(5);
});

test('a hint in easy mode costs the badge but not a budget', async ({ page }) => {
	await stubStickers(page);
	await seedSave(page, { locale: 'en', clearedThrough: 2, mode: 'easy' });
	await page.goto('/en/levels/3');
	await page.getByRole('button', { name: /open word 1/i }).click();
	await page.getByRole('button', { name: 'Hint', exact: true }).click();
	await solveOpenWord(page);
	for (const word of [2, 3]) {
		await page.getByRole('button', { name: new RegExp(`open word ${word}`, 'i') }).click();
		await solveOpenWord(page);
	}

	const progress = await page.evaluate(
		() => JSON.parse(localStorage.getItem('letter-buckets-save')!).locales.en
	);
	expect(progress.cleanLevels).toContain(3);
	expect(progress.noHelpLevels).not.toContain(3);
	expect(progress.hintUsage).toEqual({});
});
