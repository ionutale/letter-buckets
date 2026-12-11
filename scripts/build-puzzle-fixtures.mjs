// Writes the golden puzzle fixtures the native parity tests decode.
//
// Every language, world, level and word is run through the web `buildPuzzle`
// and `createPuzzleState`, so the Swift engine must reproduce the exact gaps,
// decoys and tray order. `--check` fails instead of rewriting a drifted file.
import { existsSync, mkdirSync, readFileSync, writeFileSync } from 'node:fs';
import { join, resolve } from 'node:path';
import { fileURLToPath } from 'node:url';
import { CONTENT, PACKAGE_2, PACKAGE_3 } from '../src/lib/content/index.js';
import { buildPuzzle, createPuzzleState } from '../src/lib/game/puzzle.js';

const ROOT = fileURLToPath(new URL('..', import.meta.url));
const LANGUAGES = ['en', 'it', 'ro', 'de', 'ru'];
const PACKAGES = [
	['p1', CONTENT],
	['p2', PACKAGE_2],
	['p3', PACKAGE_3]
];
const EXPECTED_ENTRIES = 2250;

function parseArgs(argv) {
	const options = {
		out: join(ROOT, 'ios', 'Generated', 'Fixtures'),
		check: false
	};
	for (let index = 0; index < argv.length; index++) {
		const argument = argv[index];
		if (argument === '--check') {
			options.check = true;
		} else if (argument === '--out') {
			const value = argv[++index];
			if (!value) {
				console.error('--out needs a directory');
				process.exit(2);
			}
			options.out = resolve(process.cwd(), value);
		} else {
			console.error(`unknown argument ${argument}`);
			process.exit(2);
		}
	}
	return options;
}

function buildFixtures() {
	const entries = [];
	const seen = new Set();
	for (const language of LANGUAGES) {
		for (const [, content] of PACKAGES) {
			for (const level of content[language].levels) {
				for (const [wordIndex, entry] of level.words.entries()) {
					const spec = buildPuzzle({
						level: level.id,
						wordIndex,
						word: entry.word,
						locale: language
					});
					const state = createPuzzleState(spec);
					const key = `${language}:${level.id}:${wordIndex}:${entry.word}`;
					if (seen.has(key)) throw new Error(`duplicate fixture ${key}`);
					seen.add(key);
					entries.push({
						language,
						level: level.id,
						wordIndex,
						word: entry.word,
						gaps: spec.gaps,
						decoys: spec.decoys,
						tiles: state.remaining.map((tile) => ({
							id: tile.id,
							letter: tile.letter,
							decoy: tile.decoy
						}))
					});
				}
			}
		}
	}
	if (entries.length !== EXPECTED_ENTRIES) {
		throw new Error(`expected ${EXPECTED_ENTRIES} fixtures, found ${entries.length}`);
	}
	return { entries };
}

function serialise(fixtures) {
	return `${JSON.stringify(fixtures, null, 2)}\n`;
}

function main() {
	const options = parseArgs(process.argv.slice(2));
	const fixtures = buildFixtures();
	const text = serialise(fixtures);
	const path = join(options.out, 'puzzles.json');

	if (options.check) {
		if (!existsSync(path)) {
			console.error(`ios puzzle fixtures are missing: ${path}`);
			console.error('run `pnpm ios:fixtures` first');
			process.exit(1);
		}
		if (readFileSync(path, 'utf8') !== text) {
			console.error(`ios puzzle fixtures are stale: ${path}`);
			console.error('run `pnpm ios:fixtures` to rewrite them');
			process.exit(1);
		}
		console.log(
			`ios puzzle fixtures are up to date: ${fixtures.entries.length.toLocaleString('en-US')} fixtures`
		);
		return;
	}

	mkdirSync(options.out, { recursive: true });
	writeFileSync(path, text);
	console.log(`wrote ${path}`);
	console.log(`ios puzzle fixtures: ${fixtures.entries.length.toLocaleString('en-US')} fixtures`);
}

main();
