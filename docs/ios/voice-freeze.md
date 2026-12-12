# Voice freeze

The iOS content exporter can pin the approved voice library so a mixed export
cannot ship silently. The freeze covers every shipped word clip:

- `static/audio/words/<language>/…` — world 1, bundled in the app;
- `static/audio/p2/words/<language>/…` — world 2 pack source;
- `static/audio/p3/words/<language>/…` — world 3 pack source.

Each manifest entry records the repository-relative path, byte size and SHA-256.
Duration is not recorded: no duration tool is part of the existing build
pipeline, and the freeze must not add a dependency. The checksum and byte size
already detect a replaced or re-encoded clip.

## Generate the manifest after the listening sign-off

The manifest is the approved set, not a snapshot of whatever is on disk. Generate
it only after ticket 06 (Romanian Gemini voice freeze) and the human listening
review are signed off; generating it from today's tree would pin the remaining
MOSS clips as approved.

```bash
pnpm content:export
node scripts/build-ios-content.mjs --write-voice-manifest ios/voice-freeze.json
```

`--write-voice-manifest` validates the content source, writes the manifest and
exits without touching `ios/Generated/Content`. Commit `ios/voice-freeze.json`
with the frozen audio. The generated file is deterministic: sorted by path, with
no timestamps.

No manifest is committed yet. Activation happens after ticket 06.

## Release and pack builds

Pass the committed manifest to fail a release export when any clip is missing,
extra or changed:

```bash
node scripts/build-ios-content.mjs \
  --require-voice-freeze ios/voice-freeze.json

# verify an existing export without rewriting it
node scripts/build-ios-content.mjs \
  --check --require-voice-freeze ios/voice-freeze.json
```

A failure exits non-zero and names the offending path and reason:

```text
voice freeze check failed (3 difference(s)):
  static/audio/words/ro/l01-w1.mp3: changed since the voice freeze (expected 4a2c187cad7c…, found 9be1f03d2a77…)
  static/audio/words/ro/l02-w1.mp3: extra clip that is not in the voice freeze
  static/audio/words/ro/l03-w1.mp3: missing clip listed in the voice freeze
```

Because the manifest covers worlds 2–3 as well, the same file is the reference
for the world 2–3 pack rebuild (ticket 07): check the source clips against it
before building packs, and no MOSS leftover can reach a pack.

If a clip change is intentional, it needs a new human listening sign-off. Then
regenerate the manifest, commit it together with the audio change, and rebuild
content, fixtures and packs.

## Development exports

`pnpm ios:content` (or `node scripts/build-ios-content.mjs` without a flag) keeps
working for day-to-day development. It prints an explicit marker so a local
export is never mistaken for a frozen release:

```text
voice freeze: not enforced (development export; pass --require-voice-freeze <manifest> for a release build)
```

`--write-voice-manifest` and `--require-voice-freeze` are mutually exclusive, and
`--write-voice-manifest` cannot be combined with `--check`.
