---
name: release-and-store-publish
description: >-
  Build, sign, verify a release APK, generate the Mihon JSON store feed, and
  publish a GitHub Release and Pages deployment on Windows PowerShell. Use ONLY
  when the user explicitly requests building/signing a release APK, verifying an
  APK, updating the store feed, or publishing a release.
---

# Release and Store Publish Runbook (Windows)

Do NOT execute any build, signing, APK verification, or publishing commands from this skill unless the user explicitly asks for release/APK/publishing work.

## Steps

1. **Confirm preconditions**:
   - Verify the user explicitly requested a release build/publish.
   - Bump `versionCode` and `versionName` in `app/build.gradle.kts`, preserving `applicationId = "app.bookorbit.mihonext"` and immutable slot IDs in `model/Identity.kt`.
2. **Prepare local signing properties outside Git**:
   - Store the signing keystore and properties outside the repository, e.g. `%LOCALAPPDATA%\bookorbit-mihon-extension\release-signing.properties`.
   - Use the same release signing key whose certificate SHA-256 matches `repo/signing-key.sha256` and use forward slashes for `storeFile`:
     ```properties
     storeFile=C:/Users/<user>/AppData/Local/bookorbit-mihon-extension/release.p12
     storePassword=YOUR_LOCAL_PASSWORD
     keyAlias=bookorbit-independent
     keyPassword=YOUR_LOCAL_PASSWORD
     ```
   - Restrict NTFS permissions to the current user (e.g., `icacls` removing inherited group access). Never commit keys, passwords, or signing properties.
3. **Run unit tests and signed release build**:
   ```powershell
   $env:BOOKORBIT_SIGNING_PROPERTIES = "$env:LOCALAPPDATA\bookorbit-mihon-extension\release-signing.properties"
   .\gradlew.bat :app:testDebugUnitTest :app:assembleRelease :app:lintDebug
   ```
   Clear `$env:BOOKORBIT_SIGNING_PROPERTIES` afterwards if no longer needed (`Remove-Item Env:BOOKORBIT_SIGNING_PROPERTIES`).
4. **Verify APK signature, manifest, and checksum**:
   ```powershell
   .\scripts\verify-apk.ps1 -Apk app\build\outputs\apk\release\app-release.apk
   ```
   Copy the verified APK to `artifacts\bookorbit-<version>-release.apk` (note `artifacts/` is gitignored).
5. **Generate the Mihon JSON store snapshot**:
   ```powershell
   python scripts/generate-repo.py `
     --apk artifacts\bookorbit-<version>-release.apk `
     --repository 10000Je/mihon-bookorbit-extension `
     --tag v<version>
   ```
6. **Commit, tag, and publish**:
   - Update `docs/RELEASE_NOTES.md`, `docs/VERIFICATION.md`, and `repo/` snapshots, commit, and create/push tag `v<version>` without rewriting existing history or overwriting past tags.
   - Create the GitHub Release with one signed APK, `repo/SHA256SUMS`, and `repo/repo.json`:
     ```powershell
     gh release create v<version> --verify-tag `
       --title "BookOrbit <version>" --notes-file path\to\release-notes.md `
       artifacts\bookorbit-<version>-release.apk repo\SHA256SUMS repo\repo.json
     ```
   - Because `github-pages` environment protection only permits `main`, trigger Pages deployment from `main`:
     ```powershell
     gh workflow run pages.yml --ref main -f release_tag=v<version>
     ```
7. **Verify public artifacts**:
   - Confirm HTTP 200 and matching SHA-256 checksums for `repo.json`, `index.json`, `SHA256SUMS`, `icon.png`, and the release `apkUrl`.
