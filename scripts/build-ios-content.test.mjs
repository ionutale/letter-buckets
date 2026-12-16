import assert from 'node:assert/strict';
import { spawnSync } from 'node:child_process';
import {
	cpSync,
	existsSync,
	mkdirSync,
	mkdtempSync,
	readFileSync,
	readdirSync,
	rmSync,
	symlinkSync,
	writeFileSync
} from 'node:fs';
import { tmpdir } from 'node:os';
import { dirname, join } from 'node:path';
import { after, before, describe, it } from 'node:test';
import { fileURLToPath } from 'node:url';

const ROOT = fileURLToPath(new URL('..', import.meta.url));
const CONTENT_SCRIPT = join(ROOT, 'scripts/build-ios-content.mjs');
const FIXTURE_SCRIPT = join(ROOT, 'scripts/build-puzzle-fixtures.mjs');
const LANGUAGES = ['en', 'it', 'ro', 'de', 'ru'];
const RELEASE_LANGUAGES = ['en', 'it'];
const PARKED_LANGUAGES = ['ro', 'de', 'ru'];
const WORLDS = ['p1', 'p2', 'p3'];
const ITALIAN_VOICES = ['narratrice', 'chiara', 'marco', 'lucia', 'giovane'];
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

function tempDir(label) {
	return mkdtempSync(join(tmpdir(), `letter-buckets-${label}-`));
}

function runContent(args, options = {}) {
	return spawnSync(process.execPath, [CONTENT_SCRIPT, ...args], {
		cwd: ROOT,
		encoding: 'utf8',
		...options
	});
}

function runFixtures(args, options = {}) {
	return spawnSync(process.execPath, ['--import', 'tsx', FIXTURE_SCRIPT, ...args], {
		cwd: ROOT,
		encoding: 'utf8',
		...options
	});
}

function walk(dir) {
	const files = [];
	for (const entry of readdirSync(dir, { withFileTypes: true })) {
		const path = join(dir, entry.name);
		if (entry.isDirectory()) files.push(...walk(path));
		else files.push(path);
	}
	return files;
}

function under(dir) {
	return existsSync(dir) ? walk(dir).map((file) => file.slice(dir.length + 1)) : [];
}

function readContent(out) {
	return JSON.parse(readFileSync(join(out, 'content.json'), 'utf8'));
}

/** A throwaway checkout with real voice audio and linked art/sfx/music. */
function prepareVoiceSource() {
	const source = tempDir('voice-source');
	mkdirSync(join(source, 'scripts'), { recursive: true });
	for (const file of [
		'content.json',
		'content.p2.json',
		'content.p3.json',
		'themes.json',
		'themes.p2.json',
		'themes.p3.json',
		'chapters.json',
		'voices.json'
	]) {
		cpSync(join(ROOT, 'scripts', file), join(source, 'scripts', file));
	}
	mkdirSync(join(source, 'static', 'audio'), { recursive: true });
	for (const dir of ['words', 'p2/words', 'p3/words']) {
		cpSync(join(ROOT, 'static/audio', dir), join(source, 'static/audio', dir), {
			recursive: true
		});
	}
	symlinkSync(join(ROOT, 'static/art'), join(source, 'static/art'), 'dir');
	symlinkSync(join(ROOT, 'static/audio/sfx'), join(source, 'static/audio/sfx'), 'dir');
	symlinkSync(join(ROOT, 'static/audio/music'), join(source, 'static/audio/music'), 'dir');
	return source;
}

/** Every clip the manifest must cover, relative to the checkout root. */
function expectedVoiceClips() {
	const clips = [];
	for (const root of ['static/audio/words', 'static/audio/p2/words', 'static/audio/p3/words']) {
		for (const file of walk(join(ROOT, root))) {
			if (file.endsWith('.mp3')) clips.push(`${root}/${file.slice(join(ROOT, root).length + 1)}`);
		}
	}
	return clips.sort();
}

describe('build-ios-content', () => {
	let out;
	let result;

	before(() => {
		// The exporter reads generated JSON that is gitignored; a clean checkout
		// must export it first, exactly like the `preios:content` hook does.
		const exported = spawnSync(
			process.execPath,
			['--import', 'tsx', join(ROOT, 'scripts/export_content.ts')],
			{ cwd: ROOT, encoding: 'utf8' }
		);
		assert.equal(exported.status, 0, exported.stderr);
		out = tempDir('content');
		result = runContent(['--out', out]);
	});

	after(() => {
		rmSync(out, { recursive: true, force: true });
	});

	it('exports only the release languages for every world and word', () => {
		assert.equal(result.status, 0, result.stderr);
		assert.match(result.stdout, /2 languages/);
		assert.match(result.stdout, /450 entries per language/);

		const content = readContent(out);
		assert.equal(content.version, 1);
		assert.equal(content.locales.length, RELEASE_LANGUAGES.length);
		assert.deepEqual(
			content.locales.map((locale) => locale.language),
			RELEASE_LANGUAGES
		);

		for (const locale of content.locales) {
			assert.deepEqual(
				locale.worlds.map((world) => world.id),
				WORLDS
			);
			let entries = 0;
			for (const world of locale.worlds) {
				assert.equal(world.levels.length, 50, `${locale.language}/${world.id} levels`);
				assert.equal(world.chapters.length, 5, `${locale.language}/${world.id} chapters`);
				assert.deepEqual(
					world.chapters.map((chapter) => chapter.id),
					[1, 2, 3, 4, 5]
				);
				for (const chapter of world.chapters) {
					assert.ok(chapter.name.trim().length > 0);
				}
				for (const level of world.levels) {
					assert.equal(level.words.length, 3);
					entries += level.words.length;
					const ids = new Set();
					const words = new Set();
					for (const [index, word] of level.words.entries()) {
						assert.equal(word.id, `${world.id}-${level.id}-${index}`);
						assert.equal(typeof word.word, 'string');
						assert.ok(word.word.length >= 3 && word.word.length <= 8);
						assert.equal(typeof word.clue, 'string');
						assert.equal(typeof word.audio, 'object');
						assert.ok(!words.has(word.word), `${locale.language}/${word.id} repeated`);
						assert.ok(!ids.has(word.id));
						ids.add(word.id);
						words.add(word.word);
					}
				}
			}
			assert.equal(entries, 450, `${locale.language} entries`);
		}

		// Parked source content stays in the repo but is never exported.
		for (const language of PARKED_LANGUAGES) {
			assert.ok(
				!content.locales.some((locale) => locale.language === language),
				`the parked ${language} locale must not be exported`
			);
		}
	});

	it('writes the five Italian narrators', () => {
		const { voices } = readContent(out);
		assert.equal(voices.length, 5);
		assert.deepEqual(
			voices.map((voice) => voice.id),
			ITALIAN_VOICES
		);
		for (const voice of voices) {
			assert.equal(voice.language, 'it');
			assert.equal(voice.folder, voice.id === 'narratrice' ? '' : voice.id);
			assert.equal(voice.default, voice.id === 'narratrice');
			assert.ok(voice.name.trim().length > 0);
		}
		assert.equal(voices.filter((voice) => voice.default).length, 1);
	});

	it('uses the right audio voice keys for every language', () => {
		const content = readContent(out);
		for (const locale of content.locales) {
			const expected = locale.language === 'it' ? ITALIAN_VOICES : ['default'];
			for (const world of locale.worlds) {
				for (const level of world.levels) {
					for (const word of level.words) {
						assert.deepEqual(
							Object.keys(word.audio).sort(),
							[...expected].sort(),
							`${locale.language}/${word.id}`
						);
					}
				}
			}
		}
	});

	it('copies exactly the world 1 assets', () => {
		const content = readContent(out);
		const plates = under(join(out, 'plates'));
		const clues = under(join(out, 'clues'));
		const clips = under(join(out, 'clips'));
		const stickers = under(join(out, 'stickers'));

		assert.equal(plates.length, 50);
		assert.equal(clues.length, 300);
		assert.equal(clips.length, 900);
		assert.equal(stickers.length, 50);

		// Only world 1 is bundled; worlds 2-3 stay pack-only.
		assert.ok(plates.every((path) => path.startsWith('p1/')));
		assert.ok(stickers.every((path) => path.startsWith('p1/')));
		assert.ok(clues.every((path) => path.includes('/p1/')));
		assert.ok(clips.every((path) => path.includes('/p1/')));

		// The parked languages have no clue or clip directory in the export.
		for (const group of ['clues', 'clips']) {
			for (const language of PARKED_LANGUAGES) {
				assert.ok(
					!existsSync(join(out, group, language)),
					`${group}/${language} must not be exported`
				);
			}
		}
		assert.deepEqual(
			readdirSync(join(out, 'clues')).sort(),
			[...RELEASE_LANGUAGES].sort(),
			'only the release languages have clue folders'
		);
		assert.deepEqual(
			readdirSync(join(out, 'clips')).sort(),
			[...RELEASE_LANGUAGES].sort(),
			'only the release languages have clip folders'
		);

		const sfx = readdirSync(join(out, 'audio/sfx')).sort();
		assert.deepEqual(sfx, SFX.map((name) => `${name}.mp3`).sort());
		assert.ok(existsSync(join(out, 'audio/music/loop.mp3')));

		for (const locale of content.locales) {
			const world = locale.worlds[0];
			for (const level of world.levels) {
				assert.ok(existsSync(join(out, level.plate)), level.plate);
				assert.ok(existsSync(join(out, level.sticker)), level.sticker);
				for (const word of level.words) {
					assert.ok(existsSync(join(out, word.clue)), word.clue);
					for (const clip of Object.values(word.audio)) {
						assert.ok(existsSync(join(out, clip)), clip);
					}
				}
			}
		}
	});

	it('keeps world 2-3 paths pack-relative', () => {
		const content = readContent(out);
		for (const locale of content.locales) {
			for (const world of locale.worlds.slice(1)) {
				for (const level of world.levels) {
					const name = String(level.id).padStart(2, '0');
					assert.equal(level.plate, `plates/l${name}.webp`);
					assert.equal(level.sticker, `stickers/l${name}.webp`);
					level.words.forEach((word, index) => {
						assert.equal(word.clue, `clues/l${name}-w${index + 1}.webp`);
						for (const clip of Object.values(word.audio)) {
							assert.equal(clip, `clips/l${name}-w${index + 1}.mp3`);
						}
					});
				}
			}
		}
	});

	it('passes --check on a fresh export', () => {
		const check = runContent(['--out', out, '--check']);
		assert.equal(check.status, 0, check.stderr);
	});

	it('fails --check on a stale output', () => {
		const stale = tempDir('stale');
		cpSync(out, stale, { recursive: true });
		const content = readContent(stale);
		content.version = 2;
		writeFileSync(join(stale, 'content.json'), `${JSON.stringify(content, null, 2)}\n`);
		const check = runContent(['--out', stale, '--check']);
		rmSync(stale, { recursive: true, force: true });
		assert.notEqual(check.status, 0);
		assert.match(check.stderr, /stale|out of date|content\.json/i);
	});

	it('refuses an --out that is the source root or an ancestor', () => {
		const source = tempDir('unsafe-source');

		const equal = runContent(['--source', source, '--out', source]);
		assert.equal(equal.status, 2, 'out equal to the source root is refused');
		assert.match(equal.stderr, /refusing unsafe --out|ancestor/i);
		assert.ok(existsSync(source), 'the refused source directory must not be deleted');

		const ancestor = runContent(['--source', source, '--out', dirname(source)]);
		assert.equal(ancestor.status, 2, 'an out above the source root is refused');
		assert.match(ancestor.stderr, /refusing unsafe --out|ancestor/i);
		assert.ok(existsSync(source), 'the refused source directory must still exist');

		rmSync(source, { recursive: true, force: true });
	});

	it('fails on a missing chapter source with a clear message', () => {
		const source = tempDir('source');
		const target = tempDir('target');
		mkdirSync(join(source, 'scripts'), { recursive: true });
		for (const file of ['content.json', 'content.p2.json', 'content.p3.json', 'themes.json']) {
			cpSync(join(ROOT, 'scripts', file), join(source, 'scripts', file));
		}
		symlinkSync(join(ROOT, 'static'), join(source, 'static'), 'dir');
		const missing = runContent(['--source', source, '--out', target]);
		rmSync(source, { recursive: true, force: true });
		rmSync(target, { recursive: true, force: true });
		assert.notEqual(missing.status, 0);
		assert.match(missing.stderr, /chapters\.json/);
		assert.match(missing.stderr, /pnpm content:export/);
	});
});

describe('voice freeze gate', () => {
	let source;
	let manifestPath;
	let out;
	let release;

	before(() => {
		const exported = spawnSync(
			process.execPath,
			['--import', 'tsx', join(ROOT, 'scripts/export_content.ts')],
			{ cwd: ROOT, encoding: 'utf8' }
		);
		assert.equal(exported.status, 0, exported.stderr);

		source = prepareVoiceSource();
		manifestPath = join(source, 'voice-freeze.json');
		const generated = runContent(['--source', source, '--write-voice-manifest', manifestPath]);
		assert.equal(generated.status, 0, generated.stderr);

		out = tempDir('voice-out');
		release = runContent([
			'--source',
			source,
			'--out',
			out,
			'--require-voice-freeze',
			manifestPath
		]);
	});

	after(() => {
		rmSync(source, { recursive: true, force: true });
		rmSync(out, { recursive: true, force: true });
	});

	it('writes a sorted manifest with path, byte size and SHA-256 for every clip', () => {
		const expected = expectedVoiceClips();
		const manifest = JSON.parse(readFileSync(manifestPath, 'utf8'));
		assert.equal(manifest.version, 1);
		assert.equal(manifest.kind, 'voice-freeze');
		assert.equal(manifest.clipCount, expected.length);
		assert.deepEqual(
			manifest.clips.map((clip) => clip.path),
			expected
		);
		assert.equal(
			manifest.totalBytes,
			manifest.clips.reduce((sum, clip) => sum + clip.bytes, 0)
		);
		for (const clip of manifest.clips) {
			assert.deepEqual(Object.keys(clip).sort(), ['bytes', 'path', 'sha256']);
			assert.ok(clip.path.startsWith('static/audio/'));
			assert.ok(clip.path.endsWith('.mp3'));
			assert.ok(Number.isInteger(clip.bytes) && clip.bytes > 0);
			assert.match(clip.sha256, /^[0-9a-f]{64}$/);
		}
		assert.ok(
			manifest.clips.some((clip) => clip.path.startsWith('static/audio/words/ro/')),
			'the Romanian world 1 clips are covered'
		);
		assert.ok(
			manifest.clips.some((clip) => clip.path.startsWith('static/audio/p3/words/ro/')),
			'the Romanian pack clips are covered too'
		);
	});

	it('accepts a release export that matches the frozen manifest', () => {
		assert.equal(release.status, 0, release.stderr);
		assert.match(
			release.stdout,
			new RegExp(`voice freeze: ${expectedVoiceClips().length.toLocaleString('en-US')} clips match`)
		);
		assert.match(release.stdout, /450 entries per language/);
		assert.ok(!release.stdout.includes('not enforced'));
	});

	it('fails an extra clip with its path and reason', () => {
		const extra = join(source, 'static/audio/words/ro/zz-moss-leftover.mp3');
		writeFileSync(extra, 'leftover clip');
		const failed = runContent([
			'--source',
			source,
			'--out',
			out,
			'--require-voice-freeze',
			manifestPath
		]);
		rmSync(extra);
		assert.notEqual(failed.status, 0);
		assert.match(failed.stderr, /voice freeze check failed/);
		assert.match(
			failed.stderr,
			/static\/audio\/words\/ro\/zz-moss-leftover\.mp3: extra clip that is not in the voice freeze/
		);
	});

	it('fails a changed clip with its path and reason', () => {
		const changed = join(source, 'static/audio/words/ro/l01-w1.mp3');
		const original = readFileSync(changed);
		writeFileSync(changed, Buffer.concat([original, Buffer.from('drift')]));
		const failed = runContent([
			'--source',
			source,
			'--out',
			out,
			'--require-voice-freeze',
			manifestPath
		]);
		writeFileSync(changed, original);
		assert.notEqual(failed.status, 0);
		assert.match(failed.stderr, /voice freeze check failed/);
		assert.match(
			failed.stderr,
			/static\/audio\/words\/ro\/l01-w1\.mp3: changed since the voice freeze/
		);
	});

	it('fails a missing clip with its path and reason', () => {
		const missing = join(source, 'static/audio/words/ro/l02-w1.mp3');
		const original = readFileSync(missing);
		rmSync(missing);
		const failed = runContent([
			'--source',
			source,
			'--out',
			out,
			'--require-voice-freeze',
			manifestPath
		]);
		writeFileSync(missing, original);
		assert.notEqual(failed.status, 0);
		assert.match(failed.stderr, /voice freeze check failed/);
		assert.match(
			failed.stderr,
			/static\/audio\/words\/ro\/l02-w1\.mp3: missing clip listed in the voice freeze/
		);
	});

	it('fails clearly when the manifest file is missing', () => {
		const failed = runContent([
			'--source',
			source,
			'--out',
			out,
			'--require-voice-freeze',
			join(source, 'no-such-manifest.json')
		]);
		assert.notEqual(failed.status, 0);
		assert.match(failed.stderr, /voice freeze manifest is missing/);
		assert.match(failed.stderr, /--write-voice-manifest/);
	});

	it('keeps development exports working and marks them unfrozen', () => {
		const development = tempDir('voice-development');
		const result = runContent(['--source', source, '--out', development]);
		assert.equal(result.status, 0, result.stderr);
		assert.match(result.stdout, /voice freeze: not enforced/);
		assert.match(result.stdout, /development export/);
		assert.ok(existsSync(join(development, 'content.json')));
		rmSync(development, { recursive: true, force: true });
	});
});

describe('build-puzzle-fixtures', () => {
	let out;
	let result;

	before(() => {
		out = tempDir('fixtures');
		result = runFixtures(['--out', out]);
	});

	after(() => {
		rmSync(out, { recursive: true, force: true });
	});

	it('writes one deterministic fixture per language, level and word', () => {
		assert.equal(result.status, 0, result.stderr);
		assert.match(result.stdout, /2,250 fixtures/);

		const { entries } = JSON.parse(readFileSync(join(out, 'puzzles.json'), 'utf8'));
		assert.equal(entries.length, 2250);

		for (const language of LANGUAGES) {
			assert.equal(entries.filter((entry) => entry.language === language).length, 450);
		}

		for (const entry of entries) {
			assert.equal(typeof entry.level, 'number');
			assert.ok([0, 1, 2].includes(entry.wordIndex));
			assert.equal(typeof entry.word, 'string');
			assert.ok(Array.isArray(entry.gaps));
			assert.ok(Array.isArray(entry.decoys));
			assert.ok(Array.isArray(entry.tiles));
			assert.deepEqual(
				entry.gaps,
				[...new Set(entry.gaps)].sort((a, b) => a - b)
			);
			assert.ok(entry.gaps.length <= entry.word.length - 2, 'two letters stay revealed');
			for (const gap of entry.gaps) {
				assert.ok(gap >= 0 && gap < entry.word.length);
			}
			for (const decoy of entry.decoys) {
				assert.ok(!entry.word.includes(decoy), `${decoy} is in ${entry.word}`);
			}
			assert.equal(entry.tiles.length, entry.gaps.length + entry.decoys.length);
			assert.deepEqual(
				entry.tiles.map((tile) => tile.id).sort(),
				entry.tiles.map((_, index) => `t${index}`).sort()
			);
			const letters = entry.tiles.filter((tile) => !tile.decoy).map((tile) => tile.letter);
			assert.deepEqual([...letters].sort(), entry.gaps.map((gap) => entry.word[gap]).sort());
			assert.deepEqual(
				entry.tiles
					.filter((tile) => tile.decoy)
					.map((tile) => tile.letter)
					.sort(),
				[...entry.decoys].sort()
			);
		}
	});

	it('is stable across runs', () => {
		const second = tempDir('fixtures-second');
		const rerun = runFixtures(['--out', second]);
		assert.equal(rerun.status, 0, rerun.stderr);
		assert.equal(
			readFileSync(join(out, 'puzzles.json'), 'utf8'),
			readFileSync(join(second, 'puzzles.json'), 'utf8')
		);
		rmSync(second, { recursive: true, force: true });
	});

	it('passes --check and fails when the fixtures drift', () => {
		const check = runFixtures(['--out', out, '--check']);
		assert.equal(check.status, 0, check.stderr);

		const stale = tempDir('fixtures-stale');
		cpSync(out, stale, { recursive: true });
		const puzzles = JSON.parse(readFileSync(join(stale, 'puzzles.json'), 'utf8'));
		puzzles.entries[0].gaps = [...puzzles.entries[0].gaps, 99];
		writeFileSync(join(stale, 'puzzles.json'), `${JSON.stringify(puzzles, null, 2)}\n`);
		const drifted = runFixtures(['--out', stale, '--check']);
		rmSync(stale, { recursive: true, force: true });
		assert.notEqual(drifted.status, 0);
		assert.match(drifted.stderr, /stale|drift|out of date/i);
	});
});
