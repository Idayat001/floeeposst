# Floe Post — signed builds on GitHub Actions

GitHub Actions builds the signed release APK and AAB. Nothing is signed or
built for release on a local machine.

## 1. Make the upload keystore (once, ever)

Run **one** of these from the project folder on a machine with a JDK
(`keytool` on PATH):

```powershell
powershell -ExecutionPolicy Bypass -File scripts/generate_keystore.ps1
```

```bash
bash scripts/generate_keystore.sh
```

The script asks only for the company's certificate details (company, unit,
city, state, country code), the key alias and two passwords. It reads no
system, user, network or location data and fills nothing in by itself.

It writes, inside `scripts/` (both names are gitignored):
- `ebunoluwagrace-upload.jks`: the upload keystore. **Back it up outside the
  project.** Play only accepts updates signed with this key; it can never be
  replaced.
- `ebunoluwagrace-keystore-base64.txt`: the same file in base64, for the
  secret below.

Never run the script again for this game once a keystore exists.

## 2. Add the four GitHub Secrets

Run these in the project folder, as the GitHub account that owns the repo
(`-R owner/repo` if needed). `gh` prompts for each value, so passwords never
land in your shell history:

```powershell
gh secret set EBUNOLUWAGRACE_KEYSTORE_BASE64 < scripts/ebunoluwagrace-keystore-base64.txt
gh secret set EBUNOLUWAGRACE_STORE_PASSWORD
gh secret set EBUNOLUWAGRACE_KEY_ALIAS
gh secret set EBUNOLUWAGRACE_KEY_PASSWORD
```

## 3. Build

`.github/workflows/android-release.yml` runs on every push (any branch) and
from the Actions tab (**Run workflow**). It:
- pins Flutter **3.47.9** (the version the game is tested with) and Java 17;
- decodes the keystore from the secret and writes `android/key.properties`;
- builds `flutter build apk --release` and `flutter build appbundle --release`,
  both signed with the release key;
- deletes the keystore and `key.properties` in an `if: always()` step;
- uploads the artifacts **floe-post-release-aab** (`app-release.aab`, for
  Play Console) and **floe-post-release-apk** (`app-release.apk`, for
  sideload testing).

Secrets are only passed through the environment and never printed.

## 4. Before each Play upload

Bump `version:` in `pubspec.yaml` (the number after `+` is the versionCode;
it must be higher than any build already uploaded).
