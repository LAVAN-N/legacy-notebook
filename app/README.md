# Legacy Notebook — Flutter App

Offline-first Flutter application for field credit collection, route navigation, inventory tracking, and home appliance sales.

---

## Architecture & Stack

- **SDK:** Dart `^3.8.0` (Flutter stable)
- **State Management:** `flutter_riverpod` (`^3.4.2`)
- **Routing:** `go_router` (`^14.2.0`) with shell navigation and URL-derived breadcrumb back-targets
- **Models:** `freezed` + `json_serializable` (generated `*.freezed.dart` and `*.g.dart` files are committed in git)
- **Local Storage:** `sqflite` (`LocalSqliteRepository`) for offline-first writes + reactive stream broadcasting
- **Remote Backend:** `supabase_flutter` (`^2.6.0`), configured via `--dart-define` (`SUPABASE_URL`, `SUPABASE_ANON_KEY`)
- **Theme & Formatting:** Context-driven `AppColors` theme extension (no raw `Colors.*` in `lib/features/`), Indian Rupee `en_IN` grouping (`₹12,00,000`)

---

## Local Setup & Running

### 1. Environment Variables
- **Supabase (`dart_defines.json`):**
  ```bash
  cp dart_defines.example.json dart_defines.json
  ```
  Fill in `SUPABASE_URL` and `SUPABASE_ANON_KEY` in `dart_defines.json` (gitignored).
- **Google Maps (`GOOGLE_MAPS_API_KEY`):** Add `GOOGLE_MAPS_API_KEY=...` to repo-root `.env` (or `android/key.properties` as `googleMapsApiKey=...`, or export in shell). Gradle reads it at build time.

### 2. Install & Generate Code
```bash
flutter pub get
dart run build_runner build --delete-conflicting-outputs
```

### 3. Run Locally
```bash
flutter run --dart-define-from-file=dart_defines.json
```

### 4. Analyze & Test
```bash
flutter analyze --no-fatal-infos
flutter test
```

---

## Authentication & Security

- **Login-Only Flow:** The app uses Supabase Email + Password authentication (`lib/features/auth/login_screen.dart` + `auth_controller.dart`). Public sign-ups are disabled in Supabase Dashboard; accounts are provisioned by an admin under **Authentication → Users**.
- **Route Guard:** `appRouterProvider` gates all routes behind Splash → `/login` when unauthenticated, and redirects to `/` once signed in.
- **Offline-First Sessions:** `supabase_flutter` caches the session locally on the device so field agents can still open and use the app offline until they explicitly sign out (via the Account button on the Dashboard app bar).

---

## Android Release Builds (Local)

For local signed APK builds, create `android/key.properties` from the template:
```bash
cp android/key.properties.example android/key.properties
```
Then build with obfuscation and debug symbols:
```bash
flutter build apk --release \
  --dart-define-from-file=dart_defines.json \
  --obfuscate \
  --split-debug-info=build/symbols
```

*(Production releases should be triggered via Git tags on `main` so GitHub Actions builds, signs, and publishes the GitHub Release automatically. See the root [README.md](../README.md).)*

---

## Database, Migrations & SQL Seeds

PostgreSQL schema, migrations, and seed references live under `supabase/`:
- `supabase/migrations/002_lock_rls_authenticated.sql` — revokes `anon` access and restricts all `public` tables, views, and storage buckets (`customer-photos`, `product-photos`, `customer-proofs`) to `authenticated` users
- `supabase/seed/001_schema_placeholder.sql`
- `supabase/seed/002_sample_data.sql`
- `supabase/seed/README.md`
