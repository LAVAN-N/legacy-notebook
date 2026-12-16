# Legacy Notebook

Offline-first **Field Credit Collection & Home Appliance Sales Management System** built with Flutter, Riverpod, SQLite (`sqflite`), and Supabase.

---

## Repository Structure

| Path | Purpose |
|---|---|
| `app/` | Flutter mobile application (Android / iOS) |
| `knowledge/` | Authoritative domain rules, database schema, and outstanding formula |
| `specs/` | Per-screen UI/UX product specifications |
| `AGENTS.md` | Non-negotiable business rules & engineering guardrails |
| `MISTAKES.md` | Append-only ledger of past bugs and guardrails |
| `.github/workflows/` | PR CI (`ci.yml`) and tag-based APK release (`release.yml`) |

---

## Local Development

1. **Configure local defines (never commit):**
   ```bash
   cd app
   cp dart_defines.example.json dart_defines.json
   # Fill in SUPABASE_URL and SUPABASE_ANON_KEY
   ```
2. **Optional local release signing & Maps key:**
   ```bash
   cp android/key.properties.example android/key.properties
   # Fill in keystore details and googleMapsApiKey
   ```
3. **Install dependencies, generate models, and run:**
   ```bash
   flutter pub get
   dart run build_runner build --delete-conflicting-outputs
   flutter run --dart-define-from-file=dart_defines.json
   ```

See [app/README.md](app/README.md) for full architecture, code-generation, and testing details.

---

## Contributing & PR Workflow (`main`)

Direct pushes to `main` should be disabled via GitHub Branch Protection.

1. Branch off `main`: `git checkout -b feat/<short-name>`
2. Make changes and regenerate Freezed/JSON files if models changed:
   ```bash
   cd app
   dart run build_runner build --delete-conflicting-outputs
   flutter analyze --no-fatal-infos
   flutter test
   ```
3. Open a Pull Request to `main` using the PR checklist.
4. `.github/workflows/ci.yml` automatically verifies:
   - `build_runner` code generation succeeds cleanly
   - `flutter analyze --no-fatal-infos` passes cleanly
   - `flutter test` passes

---

## Release & Deployment (Git Releases)

Releases are built and signed automatically by `.github/workflows/release.yml` when a semantic version tag (`v*.*.*`) is pushed.

### One-Time GitHub Repository Setup

Add the following **Repository Secrets** in **GitHub → Settings → Secrets and variables → Actions**:

| Secret | Description |
|---|---|
| `SUPABASE_URL` | Production Supabase project URL |
| `SUPABASE_ANON_KEY` | Production Supabase anon/publishable key |
| `GOOGLE_MAPS_API_KEY` | Restricted Android Google Maps SDK key |
| `ANDROID_KEYSTORE_BASE64` | Base64-encoded `.jks` release keystore (`base64 -i release.jks \| pbcopy`) |
| `KEYSTORE_PASSWORD` | Release keystore store password |
| `KEY_ALIAS` | Key alias inside the keystore |
| `KEY_PASSWORD` | Key password for the alias |

> **Important:** Back up your `.jks` keystore and passwords outside GitHub. Losing the keystore prevents installing updates over existing field-device APKs.

### Releasing a New Version

1. **Database & Auth security:**
   - Ensure public sign-ups are disabled in **Supabase Dashboard → Authentication → Sign In / Providers** and accounts are managed in **Authentication → Users**.
   - Apply any additive Supabase SQL migrations (including `app/supabase/migrations/002_lock_rls_authenticated.sql` once login-enabled builds are deployed) *before* or alongside the release.
2. **Tag `main`:**
   ```bash
   git checkout main && git pull
   git tag -a v1.0.1 -m "Release v1.0.1"
   git push origin v1.0.1
   ```
   *(Use a pre-release suffix like `v1.0.1-rc.1` to publish a GitHub Pre-release for pilot testing.)*
3. **Verify outputs:** The workflow runs `analyze` + `test`, signs and obfuscates the APK (`com.legacynotebook.app`), attaches `legacy-notebook-v1.0.1.apk` + `.sha256` to the GitHub Release, and stores `debug-symbols-v1.0.1` as a private workflow artifact.
