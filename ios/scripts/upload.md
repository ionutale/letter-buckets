# Upload Letter Buckets to App Store Connect

The archive and IPA come from `scripts/archive.sh`:

```bash
cd ios
./scripts/archive.sh --dry-run
./scripts/archive.sh --build-number 1
# ios/build/export/LetterBuckets.ipa
```

Upload with an App Store Connect **API key**. The key is a human-held secret:
never commit the `.p8` file, the key id or the issuer id to this repository.

## 1. Create the key (once, App Store Connect)

App Store Connect → Users and Access → Integrations → App Store Connect API →
Team Keys → **+**. Choose the **App Manager** role (or Admin for the first
submission), then download `AuthKey_<KEY_ID>.p8`. The key downloads once.

Store it outside the repository, in altool's standard lookup directory:

```bash
mkdir -p "$HOME/.appstoreconnect/private_keys"
mv ~/Downloads/AuthKey_<KEY_ID>.p8 \
  "$HOME/.appstoreconnect/private_keys/AuthKey_<KEY_ID>.p8"
chmod 600 "$HOME/.appstoreconnect/private_keys/AuthKey_<KEY_ID>.p8"
```

Keep the **Issuer ID** from the same page. Both values are shown only in the
portal; the issuer id is a UUID, not the team id `V3YLAFRD23`.

## 2. Export the variables in the shell

Use your own values; do not paste real values into a file in this repo.

```bash
export ASC_KEY_ID="<KEY_ID>"
export ASC_ISSUER_ID="<ISSUER_UUID>"
export ASC_KEY_PATH="$HOME/.appstoreconnect/private_keys/AuthKey_${ASC_KEY_ID}.p8"
test -f "$ASC_KEY_PATH" || echo "missing API key"
```

`altool` finds the key automatically when it is in
`~/.appstoreconnect/private_keys/AuthKey_<KEY_ID>.p8`. If it lives elsewhere,
pass the path with `--apiKey "$ASC_KEY_PATH"` only on altool versions that
accept a path; the safe portable form is the default directory above.

## 3. Validate before uploading

Validation checks the IPA, signing and App Store metadata without creating a
build in App Store Connect:

```bash
xcrun altool --validate-app \
  -f ios/build/export/LetterBuckets.ipa \
  -t ios \
  --apiKey "$ASC_KEY_ID" \
  --apiIssuer "$ASC_ISSUER_ID"
```

Fix every validation error before uploading. Common causes:

- the bundle id in the IPA is not `com.aiu-media.letterbuckets.ios`;
- the version/build already exists for this app record (raise
  `--build-number`);
- the App Store provisioning profile or Apple Distribution certificate is
  missing (rerun `scripts/archive.sh` so automatic signing can create it);
- the app record does not exist yet, or the Paid Applications Agreement is not
  active.

## 4. Upload

```bash
xcrun altool --upload-app \
  -f ios/build/export/LetterBuckets.ipa \
  -t ios \
  --apiKey "$ASC_KEY_ID" \
  --apiIssuer "$ASC_ISSUER_ID"
```

The command prints the delivery UUID. Processing usually takes a few minutes;
the build appears under TestFlight and the version page only after processing
finishes. `xcrun altool --upload-app` may print progress dots; a non-zero exit
or a `ERROR ITMS-...` line is a failure.

### GUI fallback

If the API key is unavailable, open Xcode → Window → Organizer → Archives →
select `LetterBuckets` → **Distribute App** → **App Store Connect** → **Upload**.
The same IPA can be dragged into **Transporter** from the Mac App Store.

## 5. After upload

1. App Store Connect → TestFlight → **Internal Testing** → create the group
   `Letter Buckets internal`, add the build, install it on a device.
2. Smoke-test the build (see `docs/ios/account-checklist.md`).
3. Attach the build to the App Store version, add both 1.0 listings (en-US, it)
   from `AppStore/metadata/`, the 30 screenshots (iPhone 6.9-inch and 6.5-inch +
   iPad 13-inch) from `AppStore/screenshots/`, the 23 achievements and
   `docs/ios/review-notes.txt`.
4. Submit for review.

## Secret hygiene

- `.p8`, `AuthKey_*`, `.env` and `ios/build/` are ignored.
- Never put `ASC_KEY_ID` or `ASC_ISSUER_ID` in `project.yml`, an Xcode scheme,
  `ExportOptions.plist` or a committed shell profile.
- Revoke a leaked key in App Store Connect → Integrations immediately.
