<div align="center">

# Legacy Notebook

**Field Credit Collection, Route Tracking & Home Appliance Sales — Built for Speed in the Field.**

[![CI](https://img.shields.io/github/actions/workflow/status/OWNER/REPO/ci.yml?label=CI&style=flat-square)](.github/workflows/ci.yml)
[![Release](https://img.shields.io/github/v/release/OWNER/REPO?style=flat-square&color=0F5D6B)](../../releases)
[![Flutter](https://img.shields.io/badge/Flutter-Stable-02569B?style=flat-square&logo=flutter)](https://flutter.dev)
[![Supabase](https://img.shields.io/badge/Backend-Supabase-3ECF8E?style=flat-square&logo=supabase)](https://supabase.com)

*Offline-first mobile ledger for collection agents and appliance distributors—manage daily routes, track one running customer balance, record sales & collections in seconds, and sync securely when online.*

[Download Latest APK](../../releases/latest) · [Features](#-why-legacy-notebook) · [App Preview](#-app-preview) · [Developer Setup](#-developer-setup)

</div>

---

## ✨ Why Legacy Notebook?

- **⚡ Offline-First, Zero Downtime:** Built on local SQLite + Supabase so field agents can record collections, sales, and new clients even in zero-signal zones.
- **📒 One Running Balance Per Customer:** Crystal-clear Indian Rupee (`₹12,00,000`) accounting—no confusing per-product EMIs.
- **🗺️ Route-First Workflow:** Drill down smoothly from **Weekday → Place → Area → Customer** with tap-anywhere breadcrumbs.
- **📦 Smart Inventory & SKU Control:** Dual product photos, stock & low-stock alerts, warranty tracking, and ATM-style `XXX-XXX-XXX` SKU validation with duplicate checks.
- **🔐 Locked-Down Access:** Email/Password authentication with cached offline sessions and `authenticated`-only database policies.
- **🌗 Editorial Light & Dark Themes:** Warm paper aesthetic by day, high-contrast dark mode by night.

---

## 📱 App Preview

> Drop your device screenshots into `docs/screenshots/` to display them here automatically.

| Dashboard & Summary | Route Drill-Down | Customer Ledger |
| :---: | :---: | :---: |
| ![Dashboard](docs/screenshots/dashboard.png) | ![Routes](docs/screenshots/routes.png) | ![Customer Detail](docs/screenshots/customer_detail.png) |

| Credit & Ready Sale | Collection Entry | Inventory & SKU |
| :---: | :---: | :---: |
| ![Sale](docs/screenshots/sale.png) | ![Collection](docs/screenshots/collection.png) | ![Inventory](docs/screenshots/inventory.png) |

---

## 🚀 Core Capabilities

| Module | What It Does |
|---|---|
| **Dashboard** | Today's collections, outstanding summary, quick actions, and Light/Dark theme + Account sign-out |
| **Routes** | Weekly schedule organized by Weekday → Place → Area with customer counts and area outstandings |
| **Customers** | Full client profiles, profile photo & ID proof attachments, GPS location links, and unified activity timeline |
| **Sales** | Ready & Credit sales with automatic sale-type derivation and `Advance ≤ Sale Total` enforcement |
| **Collections** | Record `PAYMENT`, `PARTIAL_PAYMENT`, or `CARRY_FORWARD` visits with remarks |
| **Inventory** | Category & brand filtering, stock thresholds, warranty/mfg dates, and real-time duplicate SKU prevention |
| **Transactions** | Searchable, filterable ledger across all collections and sales |

---

## 🛠️ Tech Stack

- **Framework:** Flutter & Dart (`^3.8.0`)
- **State & Routing:** Riverpod (`^3.4.2`) + GoRouter (`^14.2.0`)
- **Models:** Freezed + JSON Serializable
- **Persistence:** SQLite (`sqflite`) local-first store + Supabase PostgreSQL & Storage
- **CI/CD:** GitHub Actions (`ci.yml` on PRs to `main`, `release.yml` for signed & obfuscated `v*.*.*` APKs)

---

## 📂 Repository Structure

| Path | Purpose |
|---|---|
| `app/` | Flutter mobile application (Android / iOS) |
| `knowledge/` | Authoritative domain rules, database schema, and outstanding formula |
| `specs/` | Per-screen UI/UX product specifications |
| `AGENTS.md` | Non-negotiable business rules & engineering guardrails |
| `MISTAKES.md` | Append-only ledger of past bugs and guardrails |
| `.github/workflows/` | PR CI (`ci.yml`) and tag-based APK release (`release.yml`) |

---

## 💻 Developer Setup

1. **Configure local defines (never commit):**
   ```bash
   cd app
   cp dart_defines.example.json dart_defines.json
   # Fill in SUPABASE_URL and SUPABASE_ANON_KEY
   ```
2. **Optional local release signing & Maps key:**
   ```bash
   cp android/key.properties.example android/key.properties
   ```
3. **Install, generate models, and run:**
   ```bash
   flutter pub get
   dart run build_runner build --delete-conflicting-outputs
   flutter run --dart-define-from-file=dart_defines.json
   ```

See [app/README.md](app/README.md) for architecture, auth details, and testing commands.

---

<details>
<summary><strong>🔀 Contributing & Release Pipeline (Maintainers)</strong></summary>

### PR Workflow (`main`)
1. Branch off `main` (`feat/<short-name>`), run `dart run build_runner build --delete-conflicting-outputs`, `flutter analyze --no-fatal-infos`, and `flutter test`.
2. Open a Pull Request to `main`; `.github/workflows/ci.yml` verifies code generation, static analysis, and tests.

### Automated Git Releases (`v*.*.*`)
Required **GitHub Repository Secrets** (**Settings → Secrets and variables → Actions**):
`SUPABASE_URL`, `SUPABASE_ANON_KEY`, `GOOGLE_MAPS_API_KEY`, `ANDROID_KEYSTORE_BASE64`, `KEYSTORE_PASSWORD`, `KEY_ALIAS`, `KEY_PASSWORD`.

1. Ensure public sign-ups are disabled in Supabase Dashboard and any database changes are applied.
2. Tag `main`:
   ```bash
   git checkout main && git pull origin main
   git tag -a v1.0.0 -m "Release v1.0.0"
   git push origin v1.0.0
   ```
3. `.github/workflows/release.yml` builds a signed, obfuscated APK (`com.legacynotebook.app`) + `.sha256` checksum on GitHub Releases and saves debug symbols as a private workflow artifact.

</details>
