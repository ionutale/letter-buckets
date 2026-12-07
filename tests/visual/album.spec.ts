import { expect, test, type Page } from '@playwright/test';

const PIXEL =
	'iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAYAAAAfFcSJAAAADUlEQVR42mP8z8BQDwAEhQGAhKmMIQAAAABJRU5ErkJggg==';

async function seed(page: Page, locale: string): Promise<void> {
	await page.addInitScript(
		({ locale }) => {
			if (localStorage.getItem('letter-buckets-save')) return;
			const progress = {
				clearedThrough: 8,
				levelWords: {},
				unlocked: {},
				chapterStamps: [],
				cleanLevels: [1, 2, 3, 4, 5],
				noHelpLevels: [1, 2, 3],
				hintUsage: {}
			};
			const locales: Record<string, unknown> = {};
			for (const key of ['ro', 'it', 'en', 'de', 'ru']) {
				locales[key] =
					key === locale
						? progress
						: {
								clearedThrough: 0,
								levelWords: {},
								unlocked: {},
								chapterStamps: [],
								cleanLevels: [],
								noHelpLevels: [],
								hintUsage: {}
							};
			}
			localStorage.setItem(
				'letter-buckets-save',
				JSON.stringify({
					version: 1,
					settings: { muted: true, coachDone: true, installHintDismissed: true },
					locales
				})
			);
		},
		{ locale }
	);

	// The album must render deterministically whether or not the GPU render is done.
	await page.route(/\/art\/(p[23]\/)?stickers\/l\d{2}\.webp$/, (route) =>
		route.fulfill({ status: 200, contentType: 'image/png', body: Buffer.from(PIXEL, 'base64') })
	);
}

/** Waits for the progressive download queue so the bar is never in a shot. */
async function settle(page: Page): Promise<void> {
	await page
		.waitForFunction(() => localStorage.getItem('letter-buckets-downloads') !== null, null, {
			timeout: 60_000
		})
		.catch(() => undefined);
}

for (const locale of ['en', 'ro', 'it', 'de', 'ru']) {
	test(`album in ${locale}`, async ({ page }) => {
		await seed(page, locale);
		await page.goto(`/${locale}/album`);
		await settle(page);
		await expect(page.locator('.spread').first()).toBeVisible();
		await expect(page.locator('.sticker').first()).toBeVisible();
		await page.waitForFunction(() => Array.from(document.images).every((image) => image.complete));
		await expect(page).toHaveScreenshot(`album-${locale}.png`, { fullPage: true, timeout: 15_000 });
	});
}
