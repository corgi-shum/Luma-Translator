# Releasing Luma Translator

The current public release path produces unsigned, unnotarized builds. It does
not require an Apple Developer Program membership, Developer ID certificate, or
notarization credentials. Consequently, new users must follow the first-launch
instructions in the [README](../README.md#install-a-release). Sparkle EdDSA
signing authenticates in-app updates, but it is not a substitute for Developer
ID signing or notarization.

## One-time repository setup

Before publishing, the release repository and GitHub Release assets must be
publicly reachable so installed apps can fetch them. In the repository:

1. Enable GitHub Actions.
2. In **Settings → Pages**, select **GitHub Actions** as the Pages source.
3. Ensure workflows are allowed to create and update releases. The release
   workflow requests `contents: write`, `pages: write`, and `id-token: write`
   permissions itself.
4. Generate the Sparkle key pair from a local checkout:

   ```bash
   swift package resolve
   .build/artifacts/sparkle/Sparkle/bin/generate_keys
   ```

   The command stores the private key in the login Keychain and prints the
   public key. Generate this production key only once.
5. Export the private key to a private temporary directory outside the
   repository. Send it directly to GitHub from the file, without displaying it
   in the terminal or copying it through the clipboard:

   ```bash
   umask 077
   KEY_DIR="$(mktemp -d "${TMPDIR:-/tmp}/luma-sparkle-key.XXXXXX")"
   chmod 700 "$KEY_DIR"
   KEY_FILE="$KEY_DIR/sparkle-private-key.txt"
   .build/artifacts/sparkle/Sparkle/bin/generate_keys \
     -x "$KEY_FILE"
   chmod 600 "$KEY_FILE"
   gh secret set SPARKLE_PRIVATE_KEY < "$KEY_FILE"
   ```

6. Encrypt the same file with a strong, independently stored passphrase and
   place the result in offline backup storage. Verify that the encrypted backup
   decrypts successfully before deleting the plaintext:

   ```bash
   BACKUP_FILE="/Volumes/Offline Backup/luma-sparkle-private-key.txt.age"
   age -p -o "$BACKUP_FILE" "$KEY_FILE"
   age --decrypt "$BACKUP_FILE" >/dev/null
   rm -f "$KEY_FILE"
   rmdir "$KEY_DIR"
   unset KEY_FILE KEY_DIR BACKUP_FILE
   ```

   Replace `BACKUP_FILE` with a path on the intended offline storage. `age` is
   one example; equivalent authenticated encryption is acceptable. Do not
   remove the plaintext until the GitHub secret is set and the encrypted backup
   has passed its decryption check.
7. Add these GitHub Actions repository variables:

   - `SPARKLE_FEED_URL`: the absolute HTTPS URL of the Pages
     `appcast.xml`, for example
     `https://<owner>.github.io/<repository>/appcast.xml`.
   - `SPARKLE_PUBLIC_ED_KEY`: the public key printed by `generate_keys`.
   - `SPARKLE_PAGES_BASE_URL`: the absolute HTTPS Pages directory URL without
     a trailing slash, for example
     `https://<owner>.github.io/<repository>`.

The workflow downloads Sparkle 2.9.2's official `generate_appcast` and
`sign_update` tools from the upstream Sparkle GitHub Release, verifies the
pinned archive SHA-256, and uses those tools. Do not install or substitute
release-signing tools in the workflow manually.

## Publish a version

1. Choose a semantic version such as `0.1.1`. Confirm it has never been
   published and that `docs/releases/<version>.md` contains the real,
   user-facing release notes.
2. Commit the release notes and all intended release changes.
3. Create and push the matching tag:

   ```bash
   VERSION=0.1.1
   git tag "v$VERSION"
   git push origin "v$VERSION"
   ```

The tag starts `.github/workflows/release.yml`. The workflow runs the tests,
packages `Luma-Translator-<version>.dmg`, and uses the GitHub Actions
`run_number` as the numeric bundle build. It downloads any existing appcast,
validates version/build ordering, creates and validates a signed candidate,
publishes the GitHub Release, verifies its public DMG, deploys the appcast and
release notes to Pages, and verifies the deployed feed and DMG again.

Watch the workflow through completion, then verify the GitHub Release, Pages
feed, displayed release notes, and an update from the previous installed
version.

## Safe reruns and immutable artifacts

The release preparation script handles exactly three states:

- `created`: no release exists, so it creates a draft and uploads the DMG.
- `draft`: a draft exists, so it refreshes the notes and replaces only the
  draft asset.
- `published`: a public release exists, so it downloads and validates the
  already-published DMG; it does not replace that asset.

Rerun the failed tag workflow without moving or recreating the tag. A published
DMG is immutable: never delete, overwrite, or replace it after publication.
Publish corrections under a new version and tag. The workflow deliberately
restores and validates the published artifact when resuming so a newer
`run_number` cannot silently change the bytes already advertised to users.

## Key custody incident

Never commit the private key, attach it to a Release, or store its unencrypted
export. If the private key or its encrypted offline backup is lost, or if the
private key is exposed or suspected compromised, stop all releases
immediately. Do not generate a replacement key and continue this unsigned
release channel: without Developer ID signing, existing installations do not
have a safe in-place key-rotation path. Investigate and define a migration and
user communication plan before publishing anything else.
