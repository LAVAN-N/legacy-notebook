# Architecture & Directory Guide

Field Credit Collection & Home Appliance Sales Management System (Flutter + Riverpod + SQLite + Supabase).

> **Domain source of truth:** `../knowledge/` (business rules, database schema, workflows).  
> **UI tokens & rules:** `DESIGN.md` and `../AGENTS.md`.  
> **Mistake ledger:** `../MISTAKES.md` (append-only; grep before non-trivial edits).

---

## Top-Level Repository Layout

```text
legacy-notebook/
├── AGENTS.md           # Non-negotiable rules & operating guide
├── MISTAKES.md         # Append-only mistake ledger
├── knowledge/          # Domain rules, DB schema, workflows (source of truth)
├── specs/              # Per-screen product contracts
├── supabase/           # SINGLE canonical Supabase directory
│   ├── migrations/     # SQL migrations (GRANT before ENABLE ROW LEVEL SECURITY)
│   ├── functions/      # Edge functions
│   └── seed/           # Reference seed scripts
├── docs/screenshots/   # UI screenshots
└── app/                # Flutter mobile application
```

---

## `app/lib/` Structure

```text
lib/
├── main.dart                     # Bootstraps global crash capture, Maps renderer, Supabase
├── app.dart                      # MaterialApp.router, theme, localization
├── l10n/                         # ARB localization files (en, ta)
│
├── core/                         # App-wide infrastructure (zero feature imports)
│   ├── config/                   # supabase_config.dart, category_icons.dart
│   ├── router/                   # app_router.dart, navigation_shell.dart, routes.dart
│   ├── services/                 # Layer 3 offline/sync & crash logging
│   │   ├── crash_logger.dart     # Local SQLite crash_logs -> public.app_crash_logs
│   │   ├── sync_outbox.dart      # FIFO transactional outbox (sync_queue) + idempotency
│   │   └── sync_worker.dart      # Outbox/crash-log replay against Supabase RPCs
│   ├── theme/                    # AppColors, AppRadius, AppSpacing, AppTypography, AppTheme
│   ├── utils/                    # Shared pure helpers
│   │   ├── contact_actions.dart  # callPhone, openWhatsApp, openMapLocation, findLinkedCustomerByPhone
│   │   ├── currency_formatter.dart # Paisa-based formatting (CurrencyFormatter)
│   │   ├── formatters.dart       # Cached ₹ rupees() formatter & date helpers
│   │   ├── transaction_details.dart # Canonical LendDetails & CollectionDetails parsers
│   │   ├── haptics.dart, idempotency.dart, uuid.dart, weekday_constants.dart
│   └── widgets/                  # Shared reusable UI primitives
│       ├── compact_dropdown_form_field.dart # Anchored compact form dropdown
│       ├── icon_section_header.dart         # Icon + bold section header
│       ├── loading_skeleton.dart            # LoadingSkeleton, SkeletonList, PageLoadingSkeleton
│       ├── sliding_segmented_control.dart   # Sliding pill segmented toggle
│       ├── status_badge.dart                # Tinted label/status pill
│       ├── sync_status_indicator.dart       # Live cloud icon + 6-step popover
│       └── whatsapp_icon.dart               # Vector WhatsApp icon (CustomPainter)
│
├── data/                         # Models, domain math, persistence, Riverpod providers
│   ├── domain/ledger_math.dart   # Pure ledger/outstanding math (unit-tested)
│   ├── local/database_helper.dart# SQLite v19 schema (includes sync_queue & crash_logs)
│   ├── mock/                     # Seed/mock data & MockRepository
│   ├── models/                   # Freezed models (immutable)
│   ├── providers.dart            # Repository & StreamProvider wiring (useSupabaseBackend flag)
│   └── repositories/
│       ├── *_repository.dart     # Repository interfaces
│       ├── supabase_repositories.dart  # Library + shared helpers
│       ├── supabase/             # One part file per Supabase repository
│       ├── local_sqlite_repositories.dart # Library + TableBroadcaster
│       └── local/                # One part file per SQLite repository
│
└── features/                     # Feature modules (screens + controllers/ + widgets/)
    ├── auth/
    ├── collection/
    ├── customer/
    │   ├── clients_screen.dart
    │   ├── customer_detail_screen.dart
    │   ├── client_form_screen.dart           # Unified Create & Edit Client form
    │   ├── controllers/
    │   │   ├── customer_controller.dart
    │   │   └── client_form_controller.dart
    │   └── widgets/                          # Section widgets, nominee sheet, maps, photos
    ├── dashboard/
    ├── inventory/
    │   ├── inventory_categories_screen.dart
    │   ├── inventory_products_screen.dart
    │   └── widgets/
    │       ├── product_form_sheet.dart       # Unified Add & Edit Product form
    │       ├── category_form_dialog.dart     # Unified Add & Edit Category dialog
    │       ├── segmented_sku_field.dart
    │       ├── photo_crop_dialog.dart
    │       ├── product_camera_screen.dart
    │       └── product_details_sheet.dart
    ├── route/
    ├── sale/
    ├── splash/
    └── transactions/
        ├── models/transaction_item.dart      # Re-exports core/utils/transaction_details.dart
        ├── transactions_screen.dart
        └── widgets/
            ├── transaction_card.dart
            ├── transaction_summary_sheet.dart # Exact Sale/Collection financial summary
            └── custom_date_range_sheet.dart
```

---

## Conventions for Future Changes

1. **Before creating a helper or widget**, check `core/utils/` and `core/widgets/`. Reuse `SlidingSegmentedControl`, `CompactDropdownFormField`, `StatusBadge`, `IconSectionHeader`, `PageLoadingSkeleton`, and `contact_actions.dart`.
2. **One form for Create & Edit**: Follow `ProductFormSheet({Product? product})`, `CategoryFormDialog({Category? category})`, and `NewClientScreen({Customer? customer})` — never duplicate Add and Edit screens.
3. **Bottom sheets above the floating nav bar**: Always pass `useRootNavigator: true` to `showModalBottomSheet` and wrap `ListTile` lists in `Material` (not a colored `Container`).
4. **Anchored popovers**: Use `PopupMenuButton` with a `Consumer` inside when the popover displays live provider state (e.g., `SyncStatusIndicator`).
5. **Repositories**: Add new Supabase repo methods inside `data/repositories/supabase/` and matching SQLite methods inside `data/repositories/local/`.
6. **Verify every change**: Run `cd app && dart analyze lib/ test/ && flutter test` before reporting done.
