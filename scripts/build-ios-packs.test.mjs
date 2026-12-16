import assert from 'node:assert/strict';
import { spawnSync } from 'node:child_process';
import { createHash } from 'node:crypto';
import {
	copyFileSync,
	existsSync,
	mkdirSync,
	mkdtempSync,
	readFileSync,
	readdirSync,
	rmSync,
	statSync,
	symlinkSync,
	writeFileSync
} from 'node:fs';
import { tmpdir } from 'node:os';
import { join } from 'node:path';
import { after, before, describe, it } from 'node:test';
import { fileURLToPath } from 'node:url';

const ROOT = fileURLToPath(new URL('..', import.meta.url));
const PACKS_SCRIPT = join(ROOT, 'scripts/build-ios-packs.mjs');
const CONTENT = join(ROOT, 'ios/Generated/Content/content.json');
const LEVELS = 50;
const WORDS = 3;
const ITALIAN_VOICES = ['narratrice', 'chiara', 'marco', 'lucia', 'giovane'];

function tempDir(label) {
	return mkdtempSync(join(tmpdir(), `letter-buckets-packs-${label}-`));
}

function runPacks(args, options = {}) {
	return spawnSync(process.execPath, [PACKS_SCRIPT, ...args], {
		cwd: ROOT,
		encoding: 'utf8',
		...options
	});
}

function pad(value) {
	return String(value).padStart(2, '0');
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

function sha256(buffer) {
	return createHash('sha256').update(buffer).digest('hex');
}

/** Mirrors the Swift `PackManifest` / `PackFile` codable shape exactly. */
function decodeManifest(path) {
	const manifest = JSON.parse(readFileSync(path, 'utf8'));
	assert.deepEqual(Object.keys(manifest).sort(), [
		'files',
		'language',
		'totalBytes',
		'version',
		'voice',
		'world'
	]);
	assert.ok(Number.isInteger(manifest.version), 'version is an integer');
	assert.equal(typeof manifest.world, 'string');
	assert.equal(typeof manifest.language, 'string');
	assert.equal(typeof manifest.voice, 'string');
	assert.ok(Number.isInteger(manifest.totalBytes), 'totalBytes is an integer');
	assert.ok(Array.isArray(manifest.files), 'files is an array');
	for (const file of manifest.files) {
		assert.deepEqual(Object.keys(file).sort(), ['bytes', 'path', 'sha256']);
		assert.equal(typeof file.path, 'string');
		assert.ok(Number.isInteger(file.bytes) && file.bytes > 0, 'bytes is a positive integer');
		assert.match(file.sha256, /^[0-9a-f]{64}$/, 'sha256 is lowercase hex');
		assert.ok(!file.path.startsWith('/'), `${file.path} is relative`);
		assert.ok(!file.path.includes('..'), `${file.path} does not escape the pack`);
	}
	return manifest;
}

function expectedPaths(prefix, count, extension, suffix = '') {
	return Array.from(
		{ length: count },
		(_, index) => `${prefix}/l${pad(index + 1)}${suffix}.${extension}`
	);
}

/** Source file for one pack path, built from the same world/locale/voice loop. */
function originFor({ world, language, voice }, packPath) {
	const [group, name] = packPath.split('/');
	if (group === 'plates') return join(ROOT, 'static/art', world, 'levels', name);
	if (group === 'stickers') return join(ROOT, 'static/art', world, 'stickers', name);
	if (group === 'clues') return join(ROOT, 'static/art', world, 'words', language, name);
	if (group === 'clips') {
		const folder = voice === 'default' || voice === 'narratrice' ? '' : `${voice}/`;
		return join(ROOT, 'static/audio', world, 'words', language, folder, name);
	}
	throw new Error(`unknown pack path ${packPath}`);
}

describe('build-ios-packs', () => {
	let temp;
	let out;

	before(() => {
		// The pack builder reads the gitignored generated content. A clean
		// checkout must export it first, exactly like the release pipeline.
		if (!existsSync(CONTENT)) {
			const built = spawnSync('pnpm', ['ios:content'], { cwd: ROOT, encoding: 'utf8' });
			assert.equal(built.status, 0, built.stderr || built.stdout);
		}
		temp = tempDir('run');
		out = join(temp, 'packs');
	});

	after(() => {
		rmSync(temp, { recursive: true, force: true });
	});

	it('builds one pack with 400 checksummed files', () => {
		const result = runPacks(['--out', out, '--only', 'p2/en/default']);
		assert.equal(result.status, 0, result.stderr);

		const packDir = join(out, 'v1/p2/en/default');
		const manifestPath = join(packDir, 'manifest.json');
		assert.ok(existsSync(manifestPath), manifestPath);

		const manifest = decodeManifest(manifestPath);
		assert.equal(manifest.version, 1);
		assert.equal(manifest.world, 'p2');
		assert.equal(manifest.language, 'en');
		assert.equal(manifest.voice, 'default');
		assert.equal(manifest.files.length, 400);

		const paths = manifest.files.map((file) => file.path);
		const plates = paths.filter((path) => path.startsWith('plates/')).sort();
		const clues = paths.filter((path) => path.startsWith('clues/')).sort();
		const clips = paths.filter((path) => path.startsWith('clips/')).sort();
		const stickers = paths.filter((path) => path.startsWith('stickers/')).sort();

		assert.equal(plates.length, 50);
		assert.equal(clues.length, 150);
		assert.equal(clips.length, 150);
		assert.equal(stickers.length, 50);
		assert.deepEqual(plates, expectedPaths('plates', LEVELS, 'webp'));
		assert.deepEqual(stickers, expectedPaths('stickers', LEVELS, 'webp'));
		assert.deepEqual(
			clues,
			Array.from({ length: LEVELS }, (_, level) =>
				Array.from({ length: WORDS }, (_, word) => `clues/l${pad(level + 1)}-w${word + 1}.webp`)
			).flat()
		);
		assert.deepEqual(
			clips,
			Array.from({ length: LEVELS }, (_, level) =>
				Array.from({ length: WORDS }, (_, word) => `clips/l${pad(level + 1)}-w${word + 1}.mp3`)
			).flat()
		);
		assert.equal(new Set(paths).size, 400, 'no duplicate paths');

		let total = 0;
		for (const file of manifest.files) {
			const built = readFileSync(join(packDir, file.path));
			const origin = readFileSync(originFor(manifest, file.path));
			assert.ok(built.equals(origin), `${file.path} came from its own source`);
			assert.equal(file.bytes, built.length, `${file.path} bytes`);
			assert.equal(file.sha256, sha256(built), `${file.path} sha256`);
			assert.equal(statSync(join(packDir, file.path)).size, file.bytes, `${file.path} size`);
			total += file.bytes;
		}
		assert.equal(manifest.totalBytes, total, 'totalBytes is the sum');
		assert.equal(
			manifest.totalBytes,
			manifest.files.reduce((sum, file) => sum + file.bytes, 0)
		);

		// The manifest is the only file that is not declared inside itself.
		assert.deepEqual(under(packDir).sort(), ['manifest.json', ...paths].sort());
	});

	it('maps an Italian narrator pack to its voice folder', () => {
		const italianOut = join(temp, 'italian');
		const result = runPacks(['--out', italianOut, '--only', 'p3/it/chiara']);
		assert.equal(result.status, 0, result.stderr);

		const packDir = join(italianOut, 'v1/p3/it/chiara');
		const manifest = decodeManifest(join(packDir, 'manifest.json'));
		assert.equal(manifest.world, 'p3');
		assert.equal(manifest.language, 'it');
		assert.equal(manifest.voice, 'chiara');

		for (const file of manifest.files) {
			const built = readFileSync(join(packDir, file.path));
			assert.ok(
				built.equals(readFileSync(originFor(manifest, file.path))),
				`${file.path} came from static/audio|art/p3/it/${file.path.startsWith('clips/') ? 'chiara/' : ''}`
			);
		}
		assert.ok(
			existsSync(join(ROOT, 'static/audio/p3/words/it/chiara/l01-w1.mp3')),
			'the chiara folder is the source'
		);
	});

	it('builds the 12 English and Italian packs with 400 files each', () => {
		const allOut = join(temp, 'all');
		const result = runPacks(['--out', allOut]);
		assert.equal(result.status, 0, result.stderr);
		assert.match(result.stdout, /12 packs/);

		const manifests = walk(allOut).filter((path) => path.endsWith('manifest.json'));
		assert.equal(manifests.length, 12);

		const expected = new Set();
		for (const world of ['p2', 'p3']) {
			expected.add(`v1/${world}/en/default/manifest.json`);
			for (const voice of ITALIAN_VOICES) {
				expected.add(`v1/${world}/it/${voice}/manifest.json`);
			}
		}
		assert.deepEqual(new Set(manifests.map((path) => path.slice(allOut.length + 1))), expected);

		for (const manifestPath of manifests) {
			const manifest = decodeManifest(manifestPath);
			assert.equal(manifest.files.length, 400, `${manifestPath} declares 400 files`);
		}

		// The parked languages keep their sources but are never planned.
		for (const world of ['p2', 'p3']) {
			for (const language of ['ro', 'de', 'ru']) {
				assert.ok(!existsSync(join(allOut, 'v1', world, language)), `no ${language} packs`);
			}
		}

		const check = runPacks(['--out', allOut, '--check']);
		assert.equal(check.status, 0, check.stderr);
		assert.match(check.stdout, /12 packs/);
	});

	it('rejects a content export that still carries a parked locale', () => {
		const source = tempDir('parked-source');
		const target = join(temp, 'parked-target');
		mkdirSync(join(source, 'ios/Generated/Content'), { recursive: true });
		const content = JSON.parse(readFileSync(CONTENT, 'utf8'));
		content.locales.push({ language: 'ro', worlds: [] });
		writeFileSync(
			join(source, 'ios/Generated/Content/content.json'),
			`${JSON.stringify(content, null, 2)}\n`
		);
		mkdirSync(join(source, 'scripts'), { recursive: true });
		copyFileSync(join(ROOT, 'scripts/voices.json'), join(source, 'scripts/voices.json'));

		const result = runPacks(['--source', source, '--out', target]);
		rmSync(source, { recursive: true, force: true });

		assert.notEqual(result.status, 0);
		assert.match(result.stderr, /parked ro locale/);
		assert.ok(!existsSync(join(target, 'v1')), 'nothing is written for a rejected plan');
	});

	it('scopes --only to the selected pack and preserves the rest', () => {
		const scoped = join(temp, 'scoped');
		mkdirSync(scoped, { recursive: true });
		writeFileSync(join(scoped, 'notes.txt'), 'keep me');

		const first = runPacks(['--out', scoped, '--only', 'p2/en/default']);
		assert.equal(first.status, 0, first.stderr);
		const firstManifest = readFileSync(join(scoped, 'v1/p2/en/default/manifest.json'), 'utf8');

		const second = runPacks(['--out', scoped, '--only', 'p3/it/chiara']);
		assert.equal(second.status, 0, second.stderr);

		assert.ok(
			existsSync(join(scoped, 'v1/p2/en/default/manifest.json')),
			'the first pack survives a second --only build'
		);
		assert.equal(
			readFileSync(join(scoped, 'v1/p2/en/default/manifest.json'), 'utf8'),
			firstManifest,
			'the first pack is untouched'
		);
		assert.ok(existsSync(join(scoped, 'v1/p2/en/default/plates/l01.webp')));
		assert.ok(existsSync(join(scoped, 'v1/p3/it/chiara/manifest.json')));
		assert.equal(readFileSync(join(scoped, 'notes.txt'), 'utf8'), 'keep me');
	});

	it('rejects an --out that is the source root or an ancestor', () => {
		const base = tempDir('guard');
		const source = join(base, 'source');
		mkdirSync(source, { recursive: true });
		writeFileSync(join(source, 'sentinel.txt'), 'untouched');

		const equal = runPacks(['--source', source, '--out', source]);
		assert.notEqual(equal.status, 0, 'out equal to the source root is refused');
		assert.match(equal.stderr, /refusing unsafe --out|ancestor/i);
		assert.ok(existsSync(join(source, 'sentinel.txt')), 'the source survives');

		const ancestor = runPacks(['--source', source, '--out', base]);
		assert.notEqual(ancestor.status, 0, 'an out above the source root is refused');
		assert.match(ancestor.stderr, /refusing unsafe --out|ancestor/i);
		assert.ok(existsSync(join(source, 'sentinel.txt')), 'the source still survives');

		rmSync(base, { recursive: true, force: true });
	});

	it('fails when a source sticker is missing', () => {
		const source = tempDir('source');
		const target = join(temp, 'missing-sticker');
		mkdirSync(join(source, 'ios/Generated/Content'), { recursive: true });
		copyFileSync(CONTENT, join(source, 'ios/Generated/Content/content.json'));
		mkdirSync(join(source, 'scripts'), { recursive: true });
		copyFileSync(join(ROOT, 'scripts/voices.json'), join(source, 'scripts/voices.json'));
		mkdirSync(join(source, 'static/art/p2'), { recursive: true });
		symlinkSync(join(ROOT, 'static/art/p2/levels'), join(source, 'static/art/p2/levels'), 'dir');
		symlinkSync(join(ROOT, 'static/art/p2/words'), join(source, 'static/art/p2/words'), 'dir');
		symlinkSync(join(ROOT, 'static/audio'), join(source, 'static/audio'), 'dir');
		mkdirSync(join(source, 'static/art/p2/stickers'), { recursive: true });
		for (const entry of readdirSync(join(ROOT, 'static/art/p2/stickers'))) {
			if (entry === 'l50.webp') continue;
			symlinkSync(
				join(ROOT, 'static/art/p2/stickers', entry),
				join(source, 'static/art/p2/stickers', entry)
			);
		}

		const result = runPacks(['--source', source, '--out', target, '--only', 'p2/en/default']);
		rmSync(source, { recursive: true, force: true });

		assert.notEqual(result.status, 0, 'a missing sticker must fail the build');
		assert.match(result.stderr, /missing sticker/i);
		assert.match(result.stderr, /stickers\/l50\.webp/);
		assert.ok(!existsSync(join(target, 'v1')), 'nothing is written when validation fails');
	});

	it('passes --check and fails on a stale pack', () => {
		const check = runPacks(['--out', out, '--only', 'p2/en/default', '--check']);
		assert.equal(check.status, 0, check.stderr);
		assert.match(check.stdout, /up to date/);

		const stale = join(temp, 'stale-manifest');
		copyFileSync(join(out, 'v1/p2/en/default/manifest.json'), join(temp, 'saved.json'));
		mkdirSync(join(stale, 'v1/p2/en/default'), { recursive: true });
		copyFileSync(join(temp, 'saved.json'), join(stale, 'v1/p2/en/default/manifest.json'));
		const manifest = JSON.parse(
			readFileSync(join(stale, 'v1/p2/en/default/manifest.json'), 'utf8')
		);
		manifest.totalBytes += 1;
		writeFileSync(
			join(stale, 'v1/p2/en/default/manifest.json'),
			`${JSON.stringify(manifest, null, 2)}\n`
		);
		const staleCheck = runPacks(['--out', stale, '--only', 'p2/en/default', '--check']);
		assert.notEqual(staleCheck.status, 0);
		assert.match(staleCheck.stderr, /stale|checksum|manifest/i);

		const corrupt = join(temp, 'corrupt');
		mkdirSync(join(corrupt, 'v1/p2/en/default/plates'), { recursive: true });
		copyFileSync(join(temp, 'saved.json'), join(corrupt, 'v1/p2/en/default/manifest.json'));
		const original = readFileSync(join(out, 'v1/p2/en/default/plates/l01.webp'));
		const damaged = Buffer.from(original);
		damaged[damaged.length - 1] ^= 0xff;
		writeFileSync(join(corrupt, 'v1/p2/en/default/plates/l01.webp'), damaged);
		const corruptCheck = runPacks(['--out', corrupt, '--only', 'p2/en/default', '--check']);
		assert.notEqual(corruptCheck.status, 0);
		assert.match(corruptCheck.stderr, /stale|checksum|missing/i);
	});

	it('fails with a clear message when the content export is missing', () => {
		const source = tempDir('empty-source');
		const target = join(temp, 'empty-target');
		mkdirSync(target, { recursive: true });
		writeFileSync(join(target, 'sentinel.txt'), 'untouched');

		for (const args of [
			['--source', source, '--out', target],
			['--source', source, '--out', target, '--check']
		]) {
			const result = runPacks(args);
			assert.notEqual(result.status, 0);
			assert.match(result.stderr, /ios\/Generated\/Content\/content\.json/);
			assert.match(result.stderr, /pnpm ios:content/);
		}
		rmSync(source, { recursive: true, force: true });

		assert.ok(existsSync(join(target, 'sentinel.txt')), '--check and a failed build never rewrite');
		assert.ok(!existsSync(join(target, 'v1')), 'no packs are written');
	});
});
