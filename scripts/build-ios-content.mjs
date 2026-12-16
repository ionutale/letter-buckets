// Exports the web content into the native iOS tree.
//
// One slim, versioned `content.json` carries all three worlds, the two release
// languages (English and Italian), chapter names, words and the narrator
// catalog. All five source languages are still validated, but only the release
// languages are exported, so the parked RO/DE/RU content stays in the repo
// untouched and never ships. The world 1 assets are copied next to it; worlds 2
// and 3 stay downloadable and their paths in the JSON are relative to a pack
// root. `--check` verifies an existing export byte for byte instead of
// rewriting it, so a stale tree fails the build.
import { createHash } from 'node:crypto';
import {
	existsSync,
	mkdirSync,
	readFileSync,
	rmSync,
	writeFileSync,
	copyFileSync,
	readdirSync,
	statSync
} from 'node:fs';
import { dirname, isAbsolute, join, relative, resolve, sep } from 'node:path';
import { fileURLToPath } from 'node:url';

const ROOT = fileURLToPath(new URL('..', import.meta.url));
// Every source language is validated below so parked content cannot rot, but
// only the release languages are exported for 1.0.
const LANGUAGES = ['en', 'it', 'ro', 'de', 'ru'];
const RELEASE_LANGUAGES = ['en', 'it'];
const SFX = [
	'tile-pick',
	'tile-place',
	'tile-wrong',
	'ui-tap',
	'bucket-open',
	'word-complete',
	'level-complete',
	'coin'
];

// Kept in sync with src/lib/content/rules.ts; this script runs under plain
// node so it cannot import the TypeScript module. The native app mirrors the
// same tables in Task 6.
const ALPHABETS = {
	en: /^[A-Z]+$/,
	it: /^[A-Z]+$/,
	de: /^[A-ZÄÖÜ]+$/,
	ro: /^[A-ZĂÂÎȘȚ]+$/,
	ru: /^[А-ЯЁ]+$/
};
const FORBIDDEN = {
	en: [],
	it: [/[ÀÈÉÌÒÙÁÍÓÚ]/],
	de: [/ß/],
	ro: [],
	ru: []
};

const PACKAGES = [
	{ id: 'p1', content: 'content.json', themes: 'themes.json' },
	{ id: 'p2', content: 'content.p2.json', themes: 'themes.p2.json' },
	{ id: 'p3', content: 'content.p3.json', themes: 'themes.p3.json' }
];

const VERSION = 1;
const LEVELS = 50;
const WORDS_PER_LEVEL = 3;
const CHAPTERS = 5;

// The voice freeze covers every shipped word clip, including the worlds 2-3
// sources that the pack builder reads later. A release export therefore cannot
// ship a mixed voice library even though it only copies world 1. The gate is not
// enforced for 1.0 because Romanian is parked: ticket 06 freezes the library
// after launch, and only then does a release build pass `--require-voice-freeze`.
const VOICE_MANIFEST_VERSION = 1;
const VOICE_ROOTS = ['static/audio/words', 'static/audio/p2/words', 'static/audio/p3/words'];

const problems = [];

function fail(message) {
	problems.push(message);
}

function pad(value) {
	return String(value).padStart(2, '0');
}

function readJson(path) {
	return JSON.parse(readFileSync(path, 'utf8'));
}

/** True when `candidate` is `target` itself or one of its ancestors. */
function isSameOrAncestor(candidate, target) {
	const rel = relative(candidate, target);
	return rel === '' || (!isAbsolute(rel) && rel !== '..' && !rel.startsWith(`..${sep}`));
}

function parseArgs(argv) {
	const options = {
		out: join(ROOT, 'ios', 'Generated', 'Content'),
		source: ROOT,
		check: false,
		writeVoiceManifest: null,
		requireVoiceFreeze: null
	};
	for (let index = 0; index < argv.length; index++) {
		const argument = argv[index];
		if (argument === '--check') {
			options.check = true;
		} else if (argument === '--out' || argument === '--source') {
			const value = argv[++index];
			if (!value) {
				console.error(`${argument} needs a directory`);
				process.exit(2);
			}
			options[argument === '--out' ? 'out' : 'source'] = resolve(process.cwd(), value);
		} else if (argument === '--write-voice-manifest' || argument === '--require-voice-freeze') {
			const value = argv[++index];
			if (!value) {
				console.error(`${argument} needs a file`);
				process.exit(2);
			}
			const key =
				argument === '--write-voice-manifest' ? 'writeVoiceManifest' : 'requireVoiceFreeze';
			options[key] = resolve(process.cwd(), value);
		} else {
			console.error(`unknown argument ${argument}`);
			process.exit(2);
		}
	}
	if (options.writeVoiceManifest && options.requireVoiceFreeze) {
		console.error('use either --write-voice-manifest or --require-voice-freeze, not both');
		process.exit(2);
	}
	if (options.writeVoiceManifest && options.check) {
		console.error('--write-voice-manifest cannot be combined with --check');
		process.exit(2);
	}
	return options;
}

function gapCountForLevel(level) {
	const position = ((level - 1) % 10) + 1;
	if (position <= 4) return 1;
	if (position <= 7) return 2;
	if (position <= 9) return 3;
	return 4;
}

function allowedWord(language, word) {
	if (word.length < 3 || word.length > 8) return false;
	if (word !== word.toUpperCase()) return false;
	if (!ALPHABETS[language].test(word)) return false;
	return !FORBIDDEN[language].some((pattern) => pattern.test(word));
}

/** Voice ids and source folder for one language. Only Italian has narrators. */
function voicesFor(language, voices) {
	if (language !== 'it') return [{ id: 'default', folder: '' }];
	return voices.italian.map((voice) => ({
		id: voice.id,
		folder: voice.id === voices.default ? '' : `${voice.id}/`
	}));
}

/** P1 paths are relative to the bundled Content root; P2/P3 to a pack root. */
function assetPath(packageId, group, language, level, wordIndex, voice) {
	if (packageId === 'p1') {
		if (group === 'plate') return `plates/p1/l${pad(level)}.webp`;
		if (group === 'sticker') return `stickers/p1/l${pad(level)}.webp`;
		if (group === 'clue') return `clues/${language}/p1/l${pad(level)}-w${wordIndex + 1}.webp`;
		return `clips/${language}/${voice}/p1/l${pad(level)}-w${wordIndex + 1}.mp3`;
	}
	if (group === 'plate') return `plates/l${pad(level)}.webp`;
	if (group === 'sticker') return `stickers/l${pad(level)}.webp`;
	if (group === 'clue') return `clues/l${pad(level)}-w${wordIndex + 1}.webp`;
	return `clips/l${pad(level)}-w${wordIndex + 1}.mp3`;
}

function checkContent(packageId, data) {
	for (const language of LANGUAGES) {
		const locale = data[language];
		if (!locale) {
			fail(`${packageId}: missing ${language} content`);
			continue;
		}
		if (locale.levels.length !== LEVELS) {
			fail(`${packageId}/${language}: expected ${LEVELS} levels, found ${locale.levels.length}`);
		}
		locale.levels.forEach((level, index) => {
			const id = index + 1;
			const label = `${packageId}/${language}/level ${id}`;
			if (level.id !== id) fail(`${label}: level id is ${level.id}`);
			if (!level.theme?.trim()) fail(`${label}: empty theme`);
			if (level.words.length !== WORDS_PER_LEVEL) {
				fail(`${label}: expected ${WORDS_PER_LEVEL} words, found ${level.words.length}`);
			}
			const seen = new Set();
			level.words.forEach((entry, wordIndex) => {
				const word = entry.word;
				if (seen.has(word)) fail(`${label}: repeated word ${word}`);
				seen.add(word);
				if (!allowedWord(language, word)) {
					fail(`${label}: illegal ${language} word ${word}`);
				}
				const gaps = gapCountForLevel(id);
				if (gaps > word.length - 2) {
					fail(`${label}: ${gaps} gaps leave fewer than two revealed letters in ${word}`);
				}
				if (wordIndex >= WORDS_PER_LEVEL) fail(`${label}: extra word ${word}`);
			});
		});
	}
}

function checkChapters(chapters) {
	for (const packageId of ['p1', 'p2', 'p3']) {
		const names = chapters[packageId];
		if (!names) {
			fail(`chapters.json: missing ${packageId}`);
			continue;
		}
		for (const language of LANGUAGES) {
			const list = names[language];
			if (!Array.isArray(list) || list.length !== CHAPTERS) {
				fail(`chapters.json: ${packageId}/${language} has ${list?.length ?? 0} chapter names`);
				continue;
			}
			list.forEach((name, index) => {
				if (!name?.trim())
					fail(`chapters.json: ${packageId}/${language} chapter ${index + 1} is empty`);
			});
		}
	}
}

function checkThemes(packageId, themes) {
	if (!Array.isArray(themes) || themes.length !== LEVELS) {
		fail(`${packageId}: expected ${LEVELS} theme prompts, found ${themes?.length ?? 0}`);
		return;
	}
	themes.forEach((prompt, index) => {
		if (!prompt?.trim()) fail(`${packageId}: theme prompt ${index + 1} is empty`);
	});
}

function checkVoices(voices) {
	if (!voices?.italian || voices.italian.length !== 5) {
		fail(`voices.json: expected 5 Italian narrators, found ${voices?.italian?.length ?? 0}`);
		return;
	}
	const ids = new Set();
	for (const voice of voices.italian) {
		if (!voice.id || !voice.label?.trim()) fail('voices.json: narrator without id or label');
		if (ids.has(voice.id)) fail(`voices.json: duplicate narrator ${voice.id}`);
		ids.add(voice.id);
	}
	if (!ids.has(voices.default)) fail(`voices.json: default narrator ${voices.default} is missing`);
}

/** Source file for one P1 asset, or null for a package-relative world. */
function sourceFile(packageId, group, language, level, wordIndex, voice) {
	if (packageId !== 'p1') return null;
	if (group === 'plate') return `static/art/levels/l${pad(level)}.webp`;
	if (group === 'sticker') return `static/art/stickers/l${pad(level)}.webp`;
	if (group === 'clue') return `static/art/words/${language}/l${pad(level)}-w${wordIndex + 1}.webp`;
	return `static/audio/words/${language}/${voice.folder}l${pad(level)}-w${wordIndex + 1}.mp3`;
}

/**
 * Builds the slim content document plus the flat list of P1 files to copy.
 * Everything is validated here, before the output directory is touched.
 */
function build(source, packages, chapters, voices) {
	checkChapters(chapters);
	checkVoices(voices);
	for (const pkg of packages) {
		checkContent(pkg.id, pkg.data);
		checkThemes(pkg.id, pkg.themes);
	}

	const copies = [];
	const destinations = new Set();
	// Plates and stickers are language-independent, so they are queued once.
	const addCopy = (origin, destination) => {
		if (destinations.has(destination)) return;
		destinations.add(destination);
		copies.push({ origin, destination });
	};
	const locales = RELEASE_LANGUAGES.map((language) => ({
		language,
		worlds: packages.map((pkg) => {
			for (let level = 1; level <= LEVELS; level++) {
				for (const group of ['plate', 'sticker']) {
					const destination = assetPath(pkg.id, group, language, level, 0, 'default');
					const origin = sourceFile(pkg.id, group, language, level, 0, { folder: '' });
					if (origin) addCopy(origin, destination);
				}
				for (let wordIndex = 0; wordIndex < WORDS_PER_LEVEL; wordIndex++) {
					const clue = assetPath(pkg.id, 'clue', language, level, wordIndex, 'default');
					const clueSource = sourceFile(pkg.id, 'clue', language, level, wordIndex, { folder: '' });
					if (clueSource) addCopy(clueSource, clue);
					for (const voice of voicesFor(language, voices)) {
						const clip = assetPath(pkg.id, 'clip', language, level, wordIndex, voice.id);
						const clipSource = sourceFile(pkg.id, 'clip', language, level, wordIndex, voice);
						if (clipSource) addCopy(clipSource, clip);
					}
				}
			}

			const locale = pkg.data[language];
			return {
				id: pkg.id,
				chapters: chapters[pkg.id][language].map((name, index) => ({
					id: index + 1,
					name
				})),
				levels: locale.levels.map((level) => ({
					id: level.id,
					theme: level.theme,
					plate: assetPath(pkg.id, 'plate', language, level.id, 0, 'default'),
					sticker: assetPath(pkg.id, 'sticker', language, level.id, 0, 'default'),
					words: level.words.map((entry, wordIndex) => {
						const audio = {};
						for (const voice of voicesFor(language, voices)) {
							audio[voice.id] = assetPath(pkg.id, 'clip', language, level.id, wordIndex, voice.id);
						}
						return {
							id: `${pkg.id}-${level.id}-${wordIndex}`,
							word: entry.word,
							spoken: entry.spoken ?? null,
							clue: assetPath(pkg.id, 'clue', language, level.id, wordIndex, 'default'),
							audio
						};
					})
				}))
			};
		})
	}));

	for (const name of SFX) {
		addCopy(`static/audio/sfx/${name}.mp3`, `audio/sfx/${name}.mp3`);
	}
	addCopy('static/audio/music/loop.mp3', 'audio/music/loop.mp3');

	const voiceCatalog = voices.italian.map((voice) => ({
		id: voice.id,
		language: 'it',
		name: voice.label,
		folder: voice.id === voices.default ? '' : voice.id,
		default: voice.id === voices.default
	}));

	const document = {
		version: VERSION,
		locales,
		voices: voiceCatalog
	};

	const counts = {
		languages: locales.length,
		worlds: (locales[0]?.worlds ?? []).length,
		entries: locales.reduce(
			(sum, locale) =>
				sum +
				locale.worlds.reduce((total, world) => total + world.levels.length * WORDS_PER_LEVEL, 0),
			0
		),
		plates: copies.filter((copy) => copy.destination.startsWith('plates/')).length,
		clues: copies.filter((copy) => copy.destination.startsWith('clues/')).length,
		clips: copies.filter((copy) => copy.destination.startsWith('clips/')).length,
		stickers: copies.filter((copy) => copy.destination.startsWith('stickers/')).length,
		sfx: copies.filter((copy) => copy.destination.startsWith('audio/sfx/')).length,
		music: copies.filter((copy) => copy.destination.startsWith('audio/music/')).length
	};

	// Only world 1 is bundled, so the copy counts follow the release languages:
	// 150 clues and 150 clips for English plus 150 × 5 Italian narrators.
	const releasedClipVoices = RELEASE_LANGUAGES.reduce(
		(sum, language) => sum + voicesFor(language, voices).length,
		0
	);
	const expected = {
		plates: 50,
		clues: LEVELS * WORDS_PER_LEVEL * RELEASE_LANGUAGES.length,
		clips: LEVELS * WORDS_PER_LEVEL * releasedClipVoices,
		stickers: 50,
		sfx: SFX.length,
		music: 1
	};
	for (const [kind, count] of Object.entries(expected)) {
		if (counts[kind] !== count) fail(`expected ${count} ${kind}, found ${counts[kind]}`);
	}
	const entriesPerLanguage = counts.entries / counts.languages;
	if (entriesPerLanguage !== 450) {
		fail(`expected 450 entries per language, found ${entriesPerLanguage}`);
	}
	if (counts.worlds !== 3) fail(`expected 3 worlds, found ${counts.worlds}`);

	for (const copy of copies) {
		if (!existsSync(join(source, copy.origin))) {
			fail(`missing world 1 asset ${copy.origin}`);
		} else if (statSync(join(source, copy.origin)).size === 0) {
			fail(`empty world 1 asset ${copy.origin}`);
		}
	}

	return { document, copies, counts };
}

function serialise(document) {
	return `${JSON.stringify(document, null, 2)}\n`;
}

function hashFile(path) {
	return createHash('sha256').update(readFileSync(path)).digest('hex');
}

function sha256(buffer) {
	return createHash('sha256').update(buffer).digest('hex');
}

/** Every shipped voice clip below the three worlds' word-audio roots. */
function listVoiceClips(source) {
	const clips = [];
	for (const root of VOICE_ROOTS) {
		const directory = join(source, root);
		if (!existsSync(directory)) continue;
		for (const file of readdirRecursive(directory)) {
			if (file.endsWith('.mp3')) clips.push(`${root}/${file}`);
		}
	}
	return clips.sort();
}

/** Manifest of the approved voice clips: path, byte size and SHA-256 each. */
function buildVoiceManifest(source) {
	const clips = listVoiceClips(source).map((path) => {
		const buffer = readFileSync(join(source, path));
		return { path, bytes: buffer.length, sha256: sha256(buffer) };
	});
	return {
		version: VOICE_MANIFEST_VERSION,
		kind: 'voice-freeze',
		clipCount: clips.length,
		totalBytes: clips.reduce((sum, clip) => sum + clip.bytes, 0),
		clips
	};
}

function writeVoiceManifest(path, source) {
	const manifest = buildVoiceManifest(source);
	mkdirSync(dirname(path), { recursive: true });
	writeFileSync(path, serialise(manifest));
	const megabytes = (manifest.totalBytes / (1024 * 1024)).toFixed(1);
	console.log(
		`voice freeze: ${manifest.clipCount.toLocaleString('en-US')} clips, ${megabytes} MiB approved`
	);
	console.log(`wrote voice freeze manifest ${path}`);
}

/** Reads and validates a manifest, exiting with a clear error when it is unusable. */
function readVoiceManifest(path) {
	if (!existsSync(path)) {
		console.error(`voice freeze manifest is missing: ${path}`);
		console.error(
			'generate it with `--write-voice-manifest <file>` after the human listening sign-off'
		);
		process.exit(1);
	}

	let manifest;
	try {
		manifest = readJson(path);
	} catch (error) {
		console.error(`voice freeze manifest is not valid JSON: ${path} (${error.message})`);
		process.exit(1);
	}

	const invalid = [];
	if (manifest?.version !== VOICE_MANIFEST_VERSION) {
		invalid.push(`version is ${manifest?.version}, expected ${VOICE_MANIFEST_VERSION}`);
	}
	if (manifest?.kind !== 'voice-freeze') {
		invalid.push(`kind is ${manifest?.kind}, expected "voice-freeze"`);
	}
	if (!Array.isArray(manifest?.clips)) {
		invalid.push('clips is not an array');
	}
	if (Array.isArray(manifest?.clips) && manifest.clipCount !== manifest.clips.length) {
		invalid.push(`clipCount is ${manifest.clipCount}, found ${manifest.clips.length} clips`);
	}

	const approved = new Map();
	for (const clip of Array.isArray(manifest?.clips) ? manifest.clips : []) {
		if (typeof clip?.path !== 'string' || !clip.path) {
			invalid.push('a clip has no path');
			continue;
		}
		if (!Number.isInteger(clip.bytes) || clip.bytes < 0) {
			invalid.push(`${clip.path}: bytes is not a non-negative integer`);
		}
		if (typeof clip.sha256 !== 'string' || !/^[0-9a-f]{64}$/.test(clip.sha256)) {
			invalid.push(`${clip.path}: sha256 is not a lowercase hex digest`);
		}
		if (approved.has(clip.path)) invalid.push(`${clip.path}: duplicate clip path`);
		approved.set(clip.path, { bytes: clip.bytes, sha256: clip.sha256 });
	}

	if (invalid.length > 0) {
		console.error(`voice freeze manifest is invalid (${invalid.length} problem(s)): ${path}`);
		for (const problem of invalid.slice(0, 25)) console.error(`  ${problem}`);
		process.exit(1);
	}

	return approved;
}

/** Fails a release export when the on-disk voice library differs from the freeze. */
function enforceVoiceFreeze(path, source) {
	const approved = readVoiceManifest(path);
	const actual = new Map();
	for (const clipPath of listVoiceClips(source)) {
		const buffer = readFileSync(join(source, clipPath));
		actual.set(clipPath, { bytes: buffer.length, sha256: sha256(buffer) });
	}

	const differences = [];
	for (const [clipPath, expected] of approved) {
		const found = actual.get(clipPath);
		if (!found) {
			differences.push(`${clipPath}: missing clip listed in the voice freeze`);
		} else if (found.bytes !== expected.bytes || found.sha256 !== expected.sha256) {
			differences.push(
				`${clipPath}: changed since the voice freeze (expected ${expected.sha256.slice(0, 12)}…, found ${found.sha256.slice(0, 12)}…)`
			);
		}
	}
	for (const clipPath of actual.keys()) {
		if (!approved.has(clipPath)) {
			differences.push(`${clipPath}: extra clip that is not in the voice freeze`);
		}
	}

	if (differences.length > 0) {
		console.error(`voice freeze check failed (${differences.length} difference(s)):`);
		for (const line of differences.slice(0, 25)) console.error(`  ${line}`);
		if (differences.length > 25) console.error(`  … and ${differences.length - 25} more`);
		process.exit(1);
	}

	console.log(`voice freeze: ${actual.size.toLocaleString('en-US')} clips match ${path}`);
}

function developmentVoiceNote() {
	console.log(
		'voice freeze: not enforced (development export; pass --require-voice-freeze <manifest> for a release build)'
	);
}

/** Validates an existing tree against the expected document and files. */
function checkOutput(out, document, copies) {
	const expected = new Map(copies.map((copy) => [copy.destination, copy.origin]));
	expected.set('content.json', null);

	const stale = [];
	const contentPath = join(out, 'content.json');
	if (!existsSync(contentPath)) {
		stale.push('content.json is missing');
	} else if (readFileSync(contentPath, 'utf8') !== serialise(document)) {
		stale.push('content.json is stale');
	}

	for (const [destination, origin] of expected) {
		if (destination === 'content.json') continue;
		const path = join(out, destination);
		if (!existsSync(path)) {
			stale.push(`missing ${destination}`);
			continue;
		}
		if (origin) {
			const sourcePath = join(SOURCE, origin);
			if (existsSync(sourcePath) && hashFile(path) !== hashFile(sourcePath)) {
				stale.push(`${destination} does not match ${origin}`);
			}
		}
	}

	if (existsSync(out)) {
		for (const entry of readdirRecursive(out)) {
			if (!expected.has(entry)) stale.push(`unexpected ${entry}`);
		}
	}

	if (stale.length > 0) {
		console.error(`ios content export is stale (${stale.length} difference(s)):`);
		for (const line of stale.slice(0, 25)) console.error(`  ${line}`);
		process.exit(1);
	}
}

function readdirRecursive(dir) {
	const files = [];
	for (const entry of readdirSync(dir, { withFileTypes: true })) {
		const path = join(dir, entry.name);
		const relative = path.slice(dir.length + 1);
		if (entry.isDirectory()) {
			for (const child of readdirRecursive(path)) files.push(`${relative}/${child}`);
		} else {
			files.push(relative);
		}
	}
	return files;
}

let SOURCE = ROOT;

function main() {
	const options = parseArgs(process.argv.slice(2));
	SOURCE = options.source;

	if (isSameOrAncestor(options.out, options.source)) {
		console.error(`refusing unsafe --out: ${options.out}`);
		console.error(
			`--out must be a directory below the source checkout (${options.source}), not that directory or one of its ancestors`
		);
		process.exit(2);
	}

	const missing = [];
	for (const pkg of PACKAGES) {
		for (const file of [pkg.content, pkg.themes]) {
			if (!existsSync(join(SOURCE, 'scripts', file))) missing.push(`scripts/${file}`);
		}
	}
	for (const file of ['voices.json', 'chapters.json']) {
		if (!existsSync(join(SOURCE, 'scripts', file))) missing.push(`scripts/${file}`);
	}

	if (missing.length > 0) {
		console.error(`missing content source: ${missing.join(', ')}`);
		console.error('run `pnpm content:export` first, or pass --source <checkout>');
		process.exit(1);
	}

	const packages = PACKAGES.map((pkg) => ({
		...pkg,
		data: readJson(join(SOURCE, 'scripts', pkg.content)),
		themes: readJson(join(SOURCE, 'scripts', pkg.themes))
	}));
	const chapters = readJson(join(SOURCE, 'scripts', 'chapters.json'));
	const voices = readJson(join(SOURCE, 'scripts', 'voices.json'));

	// The freeze gate runs before the export plan so a drift or a missing clip
	// is reported by the manifest comparison, not as a generic missing asset.
	if (options.requireVoiceFreeze) enforceVoiceFreeze(options.requireVoiceFreeze, SOURCE);

	const { document, copies, counts } = build(SOURCE, packages, chapters, voices);

	if (problems.length > 0) {
		console.error(`content export rejected (${problems.length} problem(s)):`);
		for (const problem of problems.slice(0, 25)) console.error(`  ${problem}`);
		process.exit(1);
	}

	if (options.writeVoiceManifest) {
		writeVoiceManifest(options.writeVoiceManifest, SOURCE);
		return;
	}

	if (options.check) {
		checkOutput(options.out, document, copies);
		console.log(
			`ios content is up to date: ${counts.languages} languages, ${counts.entries / counts.languages} entries per language, ${counts.plates}/${counts.clues}/${counts.clips}/${counts.stickers} world 1 assets`
		);
		if (!options.requireVoiceFreeze) developmentVoiceNote();
		return;
	}

	rmSync(options.out, { recursive: true, force: true });
	mkdirSync(options.out, { recursive: true });
	writeFileSync(join(options.out, 'content.json'), serialise(document));
	for (const copy of copies) {
		const destination = join(options.out, copy.destination);
		mkdirSync(dirname(destination), { recursive: true });
		copyFileSync(join(SOURCE, copy.origin), destination);
	}

	console.log(
		`ios content: ${counts.languages} languages, ${counts.worlds} worlds, ${counts.entries / counts.languages} entries per language, ${document.voices.length} voices`
	);
	console.log(
		`world 1 assets: ${counts.plates} plates, ${counts.clues} clues, ${counts.clips} clips, ${counts.stickers} stickers, ${counts.sfx} sfx, ${counts.music} music`
	);
	console.log(`wrote ${options.out}`);
	if (!options.requireVoiceFreeze) developmentVoiceNote();
}

main();
