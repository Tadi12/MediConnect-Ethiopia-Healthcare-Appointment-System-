# MediConnect Ethiopia — CI/CD & Android Release Guide

This document explains how automated Continuous Integration (CI) and Android APK GitHub Releases are configured for **MediConnect Ethiopia**.

---

## 1. Existing CI Workflow (`.github/workflows/ci.yml`)

The CI workflow runs on every `push` and `pull_request` with read-only repository permissions (`contents: read`):

- **`backend` job** (`ubuntu-latest`, working directory `backend/`):
  - Sets up Node.js 22 with npm caching.
  - Installs dependencies via `npm ci`.
  - Runs TypeScript typechecking (`npx tsc --noEmit`).
  - Runs backend tests (`npm test`).
- **`mobile` job** (`ubuntu-latest`, working directory `mobile/`):
  - Sets up the stable Flutter SDK (`subosito/flutter-action@v2`, `cache: true`).
  - Installs dependencies via `flutter pub get`.
  - Runs static analysis (`flutter analyze`).
  - Runs Flutter tests (`flutter test`).

Because `ci.yml` already validates code on pushes and pull requests to `main`, `release.yml` focuses strictly on building, signing, verifying, and publishing versioned Android APKs without duplicating CI test suites.

---

## 2. Android Release Workflow (`.github/workflows/release.yml`)

The release workflow triggers **only** when a semantic version tag (e.g. `v1.0.0`, `v1.1.0`, `v2.0.0`, `v1.0.0-rc.1`) is pushed:

1. **`build-apk` job** (`permissions: contents: read`):
   - Validates that all four Android signing secrets are present before starting the build.
   - Sets up Java 17 (Temurin) and stable Flutter SDK (`subosito/flutter-action@v2`).
   - Runs `flutter pub get` in `mobile/`.
   - Decodes `ANDROID_KEYSTORE_BASE64` into `mobile/android/app/upload-keystore.jks`.
   - Builds the release APK (`flutter build apk --release`).
   - Verifies that `mobile/build/app/outputs/flutter-apk/app-release.apk` exists, is non-empty, passes `apksigner verify --print-certs`, and is **not** signed with the `Android Debug` certificate.
   - Renames the APK to `MediConnect-Ethiopia-<tag>.apk` (for example, `MediConnect-Ethiopia-v1.1.0.apk`).
   - Removes the decoded keystore file (`if: always()`) and uploads the APK as a workflow artifact.
2. **`publish-release` job** (`needs: build-apk`, `permissions: contents: write`):
   - Downloads the verified APK artifact.
   - Creates (or updates) the GitHub Release for `<tag>` titled `MediConnect Ethiopia <tag>` using `softprops/action-gh-release@v2`, with automatically generated release notes, Android installation instructions, and `MediConnect-Ethiopia-<tag>.apk` attached.

---

## 3. Android Signing Setup

[mobile/android/app/build.gradle.kts](mobile/android/app/build.gradle.kts) supports both:
- **Local builds:** `mobile/android/key.properties` + `mobile/android/app/upload-keystore.jks` (both gitignored by `mobile/android/.gitignore`).
- **CI/CD builds:** `ANDROID_KEYSTORE_PATH`, `ANDROID_KEYSTORE_PASSWORD`, `ANDROID_KEY_ALIAS`, and `ANDROID_KEY_PASSWORD` environment variables.

> **Never** commit `upload-keystore.jks`, `key.properties`, or keystore passwords to Git.

---

## 4. Required GitHub Secrets

In your GitHub repository, go to **Settings → Secrets and variables → Actions → New repository secret** and add:

| Secret Name | Value |
| --- | --- |
| `ANDROID_KEYSTORE_BASE64` | Base64-encoded contents of `mobile/android/app/upload-keystore.jks` (single line, no line breaks). |
| `ANDROID_KEYSTORE_PASSWORD` | `storePassword` from `mobile/android/key.properties`. |
| `ANDROID_KEY_ALIAS` | `keyAlias` from `mobile/android/key.properties` (e.g. `mediconnect`). |
| `ANDROID_KEY_PASSWORD` | `keyPassword` from `mobile/android/key.properties`. |

### Generate `ANDROID_KEYSTORE_BASE64` locally

**Windows (PowerShell):**
```powershell
[Convert]::ToBase64String([IO.File]::ReadAllBytes("mobile/android/app/upload-keystore.jks")) | Set-Clipboard
```
Paste the clipboard contents into the `ANDROID_KEYSTORE_BASE64` GitHub secret.

**Linux / macOS:**
```bash
base64 -w 0 mobile/android/app/upload-keystore.jks
```

---

## 5. How to Publish a Version

1. Ensure `mobile/pubspec.yaml` has the desired `version:` (e.g. `1.0.0+1`) and `ci.yml` passes on `main`.
2. Commit and push your changes to `main`, then create and push a version tag:

```bash
git add .
git commit -m "Prepare release"
git push origin main

git tag v1.0.0
git push origin v1.0.0
```

GitHub Actions will automatically run `.github/workflows/release.yml` and publish the APK under **Releases** on GitHub.

---

## 6. Troubleshooting Failed Builds

- **`Missing required GitHub secret for Android release signing`**:
  One or more of the 4 secrets in Section 4 is missing or empty in **Settings → Secrets and variables → Actions**.
- **`Decoded keystore file is empty` or `keytool` / `jarsigner` / `apksigner` password error**:
  Re-encode `mobile/android/app/upload-keystore.jks` as a single-line base64 string without extra whitespace, and verify `ANDROID_KEYSTORE_PASSWORD`, `ANDROID_KEY_ALIAS`, and `ANDROID_KEY_PASSWORD` match `mobile/android/key.properties`.
- **`APK is signed with the Android Debug certificate. Refusing to publish.`**:
  Gradle fell back to debug signing because `file(releaseStoreFilePath)` was not found or a signing property was blank. Verify `ANDROID_KEYSTORE_BASE64` decoded to `mobile/android/app/upload-keystore.jks`.
- **Re-running a tag release**:
  You can re-run the failed workflow from the **Actions** tab, or delete and recreate the tag:
  ```bash
  git tag -d v1.0.0
  git push origin :refs/tags/v1.0.0
  git tag v1.0.0
  git push origin v1.0.0
  ```
- **`App not installed` on Android**:
  If a debug-signed APK is already installed on the device, uninstall it first before installing the release APK signed with the production keystore.
