import { readdirSync, statSync } from 'node:fs';
import { join, relative, sep } from 'node:path';

const ROOT = 'build';
const INSTALL_BUDGET = 1.5 * 1024 * 1024;
const files = [];

const pad = (n) => String(n).padStart(2, '0');
const LEVEL_FILES = Array.from({ length: 50 }, (_, index) => `l${pad(index + 1)}.webp`);

function walk(dir) {
	for (const entry of readdirSync(dir, { withFileTypes: true })) {
		const path = join(dir, entry.name);
		if (entry.isDirectory()) walk(path);
		else files.push(path);
	}
}

/**
 * What the service worker puts in the install cache: the shell, app code,
 * fonts, icons, UI sounds and the music loop. Art, word audio and manifests
 * are downloaded on demand, so they belong to the deploy budget only.
 */
function isPrecached(file) {
	const path = relative(ROOT, file).split(sep).join('/');
	if (path.startsWith('manifests/')) return false;
	if (path.startsWith('audio/sfx/') || path.startsWith('audio/music/')) return true;
	return !path.startsWith('art/') && !path.startsWith('audio/');
}

/**
 * The level folder must hold exactly `l01.webp` … `l50.webp`. Counting files
 * is not enough: a missing l27 and a stray l51 would still add up to 50.
 */
function exactLevelSet(folder) {
	const prefix = `${folder}/`;
	const actual = files
		.map((file) => relative(ROOT, file).split(sep).join('/'))
		.filter((path) => path.startsWith(prefix) && !path.slice(prefix.length).includes('/'))
		.map((path) => path.slice(prefix.length));
	return {
		missing: LEVEL_FILES.filter((name) => !actual.includes(name)),
		extra: actual.filter((name) => !LEVEL_FILES.includes(name)).sort()
	};
}

walk(ROOT);

const size = files.reduce((sum, file) => sum + statSync(file).size, 0);
const precached = files.filter(isPrecached);
const installSize = precached.reduce((sum, file) => sum + statSync(file).size, 0);
const images = files.filter((file) => /\/art\/levels\/l\d{2}\.webp$/.test(file));
const wordImages = files.filter((file) => /\/art\/words\/[a-z]{2}\/l\d{2}-w\d\.webp$/.test(file));
const clips = files.filter((file) => /\/audio\/words\/[a-z]{2}\/l\d{2}-w\d\.mp3$/.test(file));
// Alternate Italian narrators live one folder deeper.
const italianVoiceClips = files.filter((file) => /\/words\/it\/[^/]+\/l\d{2}-w\d\.mp3$/.test(file));
const packageLevels = files.filter((file) => /\/art\/p[23]\/levels\/l\d{2}\.webp$/.test(file));
const packageClues = files.filter((file) =>
	/\/art\/p[23]\/words\/[a-z]{2}\/l\d{2}-w\d\.webp$/.test(file)
);
const stickers = files.filter((file) => /\/art\/stickers\/l\d{2}\.webp$/.test(file));
const p2Stickers = files.filter((file) => /\/art\/p2\/stickers\/l\d{2}\.webp$/.test(file));
const p3Stickers = files.filter((file) => /\/art\/p3\/stickers\/l\d{2}\.webp$/.test(file));

console.log(`build: ${(size / 1024 / 1024).toFixed(2)} MB`);
console.log(
	`install: ${(installSize / 1024 / 1024).toFixed(2)} MB (${precached.length} precached files)`
);
console.log(
	`images: ${images.length}, word images: ${wordImages.length}, word clips: ${clips.length}, italian voice clips: ${italianVoiceClips.length}`
);
console.log(`package levels: ${packageLevels.length}, package clues: ${packageClues.length}`);
console.log(
	`stickers: ${stickers.length}, package 2: ${p2Stickers.length}, package 3: ${p3Stickers.length}`
);

const largest = files
	.map((file) => ({ file, bytes: statSync(file).size }))
	.sort((a, b) => b.bytes - a.bytes)
	.slice(0, 10);
for (const item of largest) console.log(`${(item.bytes / 1024).toFixed(1)} KB ${item.file}`);

if (size > 45 * 1024 * 1024) {
	console.error('build is over the 45 MB budget');
	process.exit(1);
}
if (installSize > INSTALL_BUDGET) {
	console.error('install precache is over the 1.5 MB budget');
	process.exit(1);
}
if (images.length !== 50) {
	console.error(`expected 50 level images, found ${images.length}`);
	process.exit(1);
}
if (wordImages.length !== 750) {
	console.error(`expected 750 word images, found ${wordImages.length}`);
	process.exit(1);
}
if (clips.length !== 750) {
	console.error(`expected 750 word clips, found ${clips.length}`);
	process.exit(1);
}
if (italianVoiceClips.length !== 1800) {
	console.error(`expected 1800 alternate Italian clips, found ${italianVoiceClips.length}`);
	process.exit(1);
}
if (packageLevels.length !== 100) {
	console.error(`expected 100 package level illustrations, found ${packageLevels.length}`);
	process.exit(1);
}
if (packageClues.length !== 1500) {
	console.error(`expected 1500 package clues, found ${packageClues.length}`);
	process.exit(1);
}
for (const [folder, label] of [
	['art/stickers', 'package 1'],
	['art/p2/stickers', 'package 2'],
	['art/p3/stickers', 'package 3']
]) {
	const { missing, extra } = exactLevelSet(folder);
	if (missing.length > 0 || extra.length > 0) {
		console.error(
			`${label} stickers are not exactly l01–l50: missing ${missing.join(', ') || 'none'}; unexpected ${extra.join(', ') || 'none'}`
		);
		process.exit(1);
	}
}
console.log('size budget OK');
