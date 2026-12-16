// Builds the downloadable world 2-3 asset packs for the native app.
//
// Each pack is one world, one language and one voice: 50 plates, 150 clue
// images, 150 word clips and 50 stickers. The builder reads the pack-relative
// paths from `ios/Generated/Content/content.json` and maps them back to the
// source assets itself, because those paths do not identify the source pack.
// A manifest with a byte size and SHA-256 per file is written next to the
// assets and `--check` verifies an existing staging tree without rewriting it.
import { createHash } from 'node:crypto';
import {
	existsSync,
	mkdirSync,
	readFileSync,
	readdirSync,
	rmSync,
	statSync,
	writeFileSync
} from 'node:fs';
import { dirname, isAbsolute, join, relative, resolve, sep } from 'node:path';
import { fileURLToPath } from 'node:url';

const ROOT = fileURLToPath(new URL('..', import.meta.url));
const CONTENT_FILE = join('ios', 'Generated', 'Content', 'content.json');
const VOICES_FILE = join('scripts', 'voices.json');
const DEFAULT_OUT = join(ROOT, 'ios', 'Generated', 'Packs');

const VERSION = 1;
const WORLDS = ['p2', 'p3'];
// 1.0 ships English and Italian only, so the pack plan is 12 packs:
// 2 worlds × (English default + five Italian narrators).
const LANGUAGES = ['en', 'it'];
const LEVELS = 50;
const WORDS_PER_LEVEL = 3;
const FILES_PER_PACK = 400;

/** Pack path prefix for each asset group. */
const GROUP = {
	plate: 'plates',
	clue: 'clues',
	clip: 'clips',
	sticker: 'stickers'
};

function pad(value) {
	return String(value).padStart(2, '0');
}

function megabytes(bytes) {
	return (bytes / (1024 * 1024)).toFixed(1);
}

/** True when `candidate` is `target` itself or one of its ancestors. */
function isSameOrAncestor(candidate, target) {
	const rel = relative(candidate, target);
	return rel === '' || (!isAbsolute(rel) && rel !== '..' && !rel.startsWith(`..${sep}`));
}

function parseArgs(argv) {
	const options = { out: DEFAULT_OUT, source: ROOT, check: false, only: null };
	for (let index = 0; index < argv.length; index++) {
		const argument = argv[index];
		if (argument === '--check') {
			options.check = true;
		} else if (argument === '--help' || argument === '-h') {
			printUsage();
			process.exit(0);
		} else if (argument === '--out' || argument === '--source' || argument === '--only') {
			const value = argv[++index];
			if (!value) {
				console.error(`${argument} needs a value`);
				process.exit(2);
			}
			if (argument === '--only') {
				options.only = value;
			} else {
				options[argument === '--out' ? 'out' : 'source'] = resolve(process.cwd(), value);
			}
		} else {
			console.error(`unknown argument ${argument}`);
			process.exit(2);
		}
	}
	return options;
}

function printUsage() {
	console.log('usage: node scripts/build-ios-packs.mjs [--out <dir>] [--check]');
	console.log('');
	console.log('  --out <dir>     staging root, default ios/Generated/Packs');
	console.log('  --check         verify the staging tree without rewriting it');
	console.log('  --source <dir>  checkout to read from, default the repo root');
	console.log('  --only <pack>   build one world/language/voice pack (test hook)');
}

function failWith(title, problems) {
	console.error(`${title} (${problems.length} problem(s)):`);
	for (const problem of problems.slice(0, 25)) console.error(`  ${problem}`);
	if (problems.length > 25) console.error(`  … and ${problems.length - 25} more`);
	process.exit(1);
}

function readJson(path) {
	return JSON.parse(readFileSync(path, 'utf8'));
}

/** Italian narrator ids and the source folder for each. */
function readVoices(voices, fail) {
	const narrators = Array.isArray(voices?.italian) ? voices.italian : [];
	if (narrators.length !== 5) {
		fail(`scripts/voices.json: expected 5 Italian narrators, found ${narrators.length}`);
	}
	const ids = [];
	const folder = new Map();
	for (const voice of narrators) {
		if (typeof voice?.id !== 'string' || !voice.id) {
			fail('scripts/voices.json: narrator without an id');
			continue;
		}
		if (ids.includes(voice.id)) {
			fail(`scripts/voices.json: duplicate narrator ${voice.id}`);
			continue;
		}
		ids.push(voice.id);
		folder.set(voice.id, voice.id === voices.default ? '' : `${voice.id}/`);
	}
	if (!ids.includes(voices?.default)) {
		fail(`scripts/voices.json: default narrator ${voices?.default} is missing`);
	}
	return { ids, folder };
}

function expectedAudioKeys(language, italianVoices) {
	return language === 'it' ? italianVoices : ['default'];
}

function sameKeys(actual, expected) {
	const actualKeys = Object.keys(actual ?? {}).sort();
	const expectedKeys = [...expected].sort();
	return (
		actualKeys.length === expectedKeys.length &&
		actualKeys.every((key, index) => key === expectedKeys[index])
	);
}

/**
 * Builds the full 12-pack plan from the content document, validating every
 * path against the flat pack contract. Nothing is read from `static/` yet.
 */
function buildPlan(content, voices, only) {
	const problems = [];
	const fail = (message) => problems.push(message);

	if (content?.version !== VERSION) {
		fail(`content.json is version ${content?.version}, expected ${VERSION}`);
	}

	const italian = readVoices(voices, fail);

	const locales = new Map();
	for (const locale of Array.isArray(content?.locales) ? content.locales : []) {
		if (locales.has(locale.language)) fail(`content.json repeats the ${locale.language} locale`);
		locales.set(locale.language, locale);
	}
	for (const language of locales.keys()) {
		if (!LANGUAGES.includes(language)) {
			fail(
				`content.json exports the parked ${language} locale; rebuild it with the en/it exporter`
			);
		}
	}

	const packs = [];
	for (const language of LANGUAGES) {
		const locale = locales.get(language);
		if (!locale) {
			fail(`content.json is missing the ${language} locale`);
			continue;
		}
		const audioVoices = expectedAudioKeys(language, italian.ids);

		for (const worldId of WORLDS) {
			const world = (locale.worlds ?? []).find((entry) => entry.id === worldId);
			if (!world) {
				fail(`${language}: content.json is missing world ${worldId}`);
				continue;
			}
			if (world.levels?.length !== LEVELS) {
				fail(
					`${language}/${worldId}: expected ${LEVELS} levels, found ${world.levels?.length ?? 0}`
				);
			}
			const levels = Array.isArray(world.levels) ? world.levels : [];
			for (const [index, level] of levels.entries()) {
				const id = index + 1;
				const label = `${language}/${worldId}/level ${id}`;
				if (level.id !== id) fail(`${label}: level id is ${level.id}`);
				if (typeof level.theme !== 'string' || !level.theme.trim()) {
					fail(`${label}: empty theme`);
				}
				if (level.words?.length !== WORDS_PER_LEVEL) {
					fail(`${label}: expected ${WORDS_PER_LEVEL} words, found ${level.words?.length ?? 0}`);
				}
			}

			const packVoices = language === 'it' ? italian.ids : ['default'];
			for (const voice of packVoices) {
				const sourceFolder = language === 'it' ? (italian.folder.get(voice) ?? '') : '';
				const pack = {
					world: worldId,
					language,
					voice,
					sourceFolder,
					files: []
				};
				const plates = [];
				const clues = [];
				const clips = [];
				const stickers = [];

				for (const [index, level] of levels.entries()) {
					const id = index + 1;
					const name = `l${pad(id)}`;
					const label = `${language}/${worldId}/${voice}/level ${id}`;

					const plate = `${GROUP.plate}/${name}.webp`;
					const sticker = `${GROUP.sticker}/${name}.webp`;
					if (level.plate !== plate) {
						fail(`${label}: plate path is ${level.plate}, expected ${plate}`);
					}
					if (level.sticker !== sticker) {
						fail(`${label}: sticker path is ${level.sticker}, expected ${sticker}`);
					}
					plates.push({
						path: plate,
						kind: 'plate',
						origin: `static/art/${worldId}/levels/${name}.webp`
					});
					stickers.push({
						path: sticker,
						kind: 'sticker',
						origin: `static/art/${worldId}/stickers/${name}.webp`
					});

					const words = Array.isArray(level.words) ? level.words : [];
					for (const [wordIndex, word] of words.entries()) {
						const wordName = `${name}-w${wordIndex + 1}`;
						const clue = `${GROUP.clue}/${wordName}.webp`;
						const clip = `${GROUP.clip}/${wordName}.mp3`;
						if (word.clue !== clue) {
							fail(`${label}: clue path is ${word.clue}, expected ${clue}`);
						}
						if (!sameKeys(word.audio, audioVoices)) {
							fail(
								`${label}: audio keys are ${Object.keys(word.audio ?? {}).join(', ') || 'none'}, expected ${audioVoices.join(', ')}`
							);
						}
						for (const audioVoice of audioVoices) {
							if (word.audio?.[audioVoice] !== clip) {
								fail(
									`${label}: ${audioVoice} clip is ${word.audio?.[audioVoice]}, expected ${clip}`
								);
							}
						}
						clues.push({
							path: clue,
							kind: 'clue',
							origin: `static/art/${worldId}/words/${language}/${wordName}.webp`
						});
						clips.push({
							path: clip,
							kind: 'clip',
							origin: `static/audio/${worldId}/words/${language}/${sourceFolder}${wordName}.mp3`
						});
					}
				}

				pack.files = [...plates, ...clues, ...clips, ...stickers];
				const counts = {
					plates: plates.length,
					clues: clues.length,
					clips: clips.length,
					stickers: stickers.length
				};
				if (
					counts.plates !== LEVELS ||
					counts.clues !== LEVELS * WORDS_PER_LEVEL ||
					counts.clips !== LEVELS * WORDS_PER_LEVEL ||
					counts.stickers !== LEVELS
				) {
					fail(
						`${language}/${worldId}/${voice}: expected 50/150/150/50 assets, found ${counts.plates}/${counts.clues}/${counts.clips}/${counts.stickers}`
					);
				}
				if (pack.files.length !== FILES_PER_PACK) {
					fail(
						`${language}/${worldId}/${voice}: expected ${FILES_PER_PACK} files, found ${pack.files.length}`
					);
				}
				if (new Set(pack.files.map((file) => file.path)).size !== pack.files.length) {
					fail(`${language}/${worldId}/${voice}: duplicate pack path`);
				}
				packs.push(pack);
			}
		}
	}

	let selected = packs;
	if (only) {
		selected = packs.filter((pack) => `${pack.world}/${pack.language}/${pack.voice}` === only);
		if (selected.length === 0) {
			fail(`--only ${only} does not match a world 2-3 pack`);
		}
	}

	// 2 worlds × (English default + five Italian narrators) = 12 packs.
	const expectedPacks = WORLDS.length * (1 + italian.ids.length);
	if (packs.length !== expectedPacks) {
		fail(`expected ${expectedPacks} packs, planned ${packs.length}`);
	}

	return { packs: selected, problems };
}

/** Fails before the output tree is touched when a source asset is missing. */
function checkSources(source, packs, fail) {
	for (const pack of packs) {
		const label = `${pack.world}/${pack.language}/${pack.voice}`;
		for (const file of pack.files) {
			const path = join(source, file.origin);
			if (!existsSync(path)) {
				fail(`missing ${file.kind} ${file.origin} (${label})`);
			} else if (statSync(path).size === 0) {
				fail(`empty ${file.kind} ${file.origin} (${label})`);
			}
		}
	}
}

function sha256(buffer) {
	return createHash('sha256').update(buffer).digest('hex');
}

function sourceEntries(source, pack) {
	return pack.files.map((file) => {
		const buffer = readFileSync(join(source, file.origin));
		return {
			path: file.path,
			bytes: buffer.length,
			sha256: sha256(buffer),
			buffer
		};
	});
}

function manifestFor(pack, entries) {
	return {
		version: VERSION,
		world: pack.world,
		language: pack.language,
		voice: pack.voice,
		totalBytes: entries.reduce((sum, entry) => sum + entry.bytes, 0),
		files: entries.map((entry) => ({
			path: entry.path,
			bytes: entry.bytes,
			sha256: entry.sha256
		}))
	};
}

function serialise(manifest) {
	return `${JSON.stringify(manifest, null, 2)}\n`;
}

/**
 * Clears only the builder-owned tree: all of `<out>/v1` for a full build, or
 * just the selected pack directories for `--only`. Nothing else in `--out`
 * (or its parents) is ever removed.
 */
function clearPackTree(options, packs) {
	const v1 = join(options.out, 'v1');
	if (!existsSync(v1)) return;
	if (!options.only) {
		rmSync(v1, { recursive: true, force: true });
		return;
	}
	for (const pack of packs) {
		rmSync(join(v1, pack.world, pack.language, pack.voice), {
			recursive: true,
			force: true
		});
	}
}

function build(options, packs) {
	clearPackTree(options, packs);

	let files = 0;
	let bytes = 0;
	for (const pack of packs) {
		const entries = sourceEntries(options.source, pack);
		const packDir = join(options.out, 'v1', pack.world, pack.language, pack.voice);
		for (const entry of entries) {
			const destination = join(packDir, entry.path);
			mkdirSync(dirname(destination), { recursive: true });
			writeFileSync(destination, entry.buffer);
		}
		writeFileSync(join(packDir, 'manifest.json'), serialise(manifestFor(pack, entries)));
		files += entries.length;
		bytes += entries.reduce((sum, entry) => sum + entry.bytes, 0);
	}

	console.log(
		`ios packs: ${packs.length} pack${packs.length === 1 ? '' : 's'}, ${files.toLocaleString('en-US')} files, ${megabytes(bytes)} MiB total, ${megabytes(bytes / packs.length)} MiB per pack`
	);
	console.log(`wrote ${options.out}`);
}

function walkFiles(dir, base = dir) {
	const files = [];
	for (const entry of readdirSync(dir, { withFileTypes: true })) {
		const path = join(dir, entry.name);
		if (entry.isDirectory()) {
			files.push(...walkFiles(path, base));
		} else {
			files.push(
				path
					.slice(base.length + 1)
					.split('\\')
					.join('/')
			);
		}
	}
	return files;
}

/** Compares the staging tree with the sources without writing anything. */
function check(options, packs) {
	const stale = [];
	const expected = new Map();
	let files = 0;
	let bytes = 0;

	for (const pack of packs) {
		const directory = `v1/${pack.world}/${pack.language}/${pack.voice}`;
		const entries = sourceEntries(options.source, pack);
		const manifest = manifestFor(pack, entries);
		const manifestName = `${directory}/manifest.json`;
		expected.set(manifestName, null);

		const manifestPath = join(options.out, manifestName);
		if (!existsSync(manifestPath)) {
			stale.push(`${manifestName} is missing`);
		} else if (readFileSync(manifestPath, 'utf8') !== serialise(manifest)) {
			stale.push(`${manifestName} is stale`);
		}

		for (const entry of entries) {
			const name = `${directory}/${entry.path}`;
			expected.set(name, entry);
			files++;
			bytes += entry.bytes;
			const built = join(options.out, name);
			if (!existsSync(built)) {
				stale.push(`missing ${name}`);
				continue;
			}
			const buffer = readFileSync(built);
			if (buffer.length !== entry.bytes || sha256(buffer) !== entry.sha256) {
				stale.push(`${name} does not match ${pack.world}/${pack.language}/${pack.voice}`);
			}
		}
	}

	if (existsSync(options.out)) {
		for (const name of walkFiles(options.out)) {
			if (!expected.has(name)) stale.push(`unexpected ${name}`);
		}
	}

	if (stale.length > 0) {
		failWith('ios packs are stale', stale);
	}

	console.log(
		`ios packs are up to date: ${packs.length} pack${packs.length === 1 ? '' : 's'}, ${files.toLocaleString('en-US')} files, ${megabytes(bytes)} MiB`
	);
}

function main() {
	const options = parseArgs(process.argv.slice(2));

	if (isSameOrAncestor(options.out, options.source)) {
		console.error(`refusing unsafe --out: ${options.out}`);
		console.error(
			`--out must be a directory below the source checkout (${options.source}), not that directory or one of its ancestors`
		);
		process.exit(2);
	}

	const contentPath = join(options.source, CONTENT_FILE);
	if (!existsSync(contentPath)) {
		console.error(`missing generated content: ${CONTENT_FILE}`);
		console.error('run `pnpm ios:content` first, then rebuild the packs');
		process.exit(1);
	}

	const voicesPath = join(options.source, VOICES_FILE);
	if (!existsSync(voicesPath)) {
		console.error(`missing content source: ${VOICES_FILE}`);
		console.error('run `pnpm content:export` first, or pass --source <checkout>');
		process.exit(1);
	}

	let content;
	let voices;
	try {
		content = readJson(contentPath);
		voices = readJson(voicesPath);
	} catch (error) {
		console.error(`could not read the content export: ${error.message}`);
		console.error('run `pnpm ios:content` first, then rebuild the packs');
		process.exit(1);
	}

	const { packs, problems } = buildPlan(content, voices, options.only);
	if (problems.length > 0) failWith('pack plan rejected', problems);

	const sourceProblems = [];
	checkSources(options.source, packs, (message) => sourceProblems.push(message));
	if (sourceProblems.length > 0) failWith('pack sources are incomplete', sourceProblems);

	if (options.check) {
		check(options, packs);
		return;
	}
	build(options, packs);
}

main();
