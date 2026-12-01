# Budget&Buddy — Progress Audit & Tracking

> Historical prototype tracking. Current monorepo progress and accepted integration boundaries are in [PROJECT_STATUS](../../docs/PROJECT_STATUS.md); remaining work is in [MVP_FINAL_EXTENSION_PLAN](../../docs/MVP_FINAL_EXTENSION_PLAN.md). Preserve the dated evidence below; do not treat it as the active source/runtime status.

## Current Status Overview
- **Project Type**: Flutter / Dart (Mobile & Desktop compatible)
- **Active Phase**: Phase 8 — Activity & Expense Templates, Advanced Reports (Future Scope Post-MVP)
- **MVP Status**: FR1–FR6 Core MVP COMPLETED & VERIFIED.
- **Future Scope Prototype**: Phase 7 (Trips & Group Budgets Prototype) COMPLETED & VERIFIED.
- **Verification Run (2026-10-26)**:
  - `flutter pub get`: Exit code 0 (clean dependency resolution).
  - `flutter analyze`: **0 issues found** (clean static analysis).
  - `flutter test`: **18 tests passed** (16 unit tests + 2 widget tests).

## Task Status Matrix

| Task / Feature | Classification | Notes |
|---|---|---|
| Core Constants & Formatters (`lib/core/constants/`) | VERIFIED | AppColors, AppConstants, Formatters (VND, dates), AppRoutes |
| Theme System (`lib/core/theme/`) | VERIFIED | Light theme with green palette (`#2E9B67`), M3 typography |
| Core Reusable Widgets (`lib/core/widgets/`) | VERIFIED | AppButton, AppCard, BudgetProgressBar, TransactionTile, CategoryChip, EmptyState, AmountText |
| Domain Entities & Repos (`lib/domain/`) | VERIFIED | User, Category, Transaction, Budget, Notification, Trip, ActivityTemplate |
| Seed Mock Data (`lib/core/mock_data.dart`) | VERIFIED | Seed transactions, budgets, notifications, trips, test & demo users |
| Mock Repositories (`lib/data/repos/`) | VERIFIED | In-memory CRUD for Auth, Transaction, Budget, Notification, Trip |
| Domain Use Cases (`lib/domain/usecases/`) | VERIFIED | DashboardSummary, MonthlyTrend, BudgetProgress, Transaction CRUD/filter |
| AI Parser Service (`lib/core/services/`) | VERIFIED | Rule-based regex NLP parser for Vietnamese expenses with fallback |
| Auth Controllers & Pages (`lib/features/auth/`) | VERIFIED | AuthController, LoginPage, RegisterPage with Demo login flow |
| **App Shell & Main Navigation (`HomeShell`)** | **VERIFIED** | BottomAppBar with 4 tabs (Home, Transactions, Budgets, Profile) & center docked FAB |
| **Visible Dashboard Page (`DashboardPage`)** | **VERIFIED** | User greeting, notification badge, month switcher, budget summary card, weekly chart, category breakdown, recent transactions |
| **Manual Transaction Management (`TransactionsPage`)** | **VERIFIED** | Search by title/note, category filter chips, total summary bar, swipe-to-delete with undo, tap-to-edit |
| **Natural-Language Expense Modal Flow (`AiExpenseSheet`)** | **VERIFIED** | Natural language text entry, quick suggestion chips, candidate preview card, edit/save flow |
| **Manual Expense Entry (`AddTransactionSheet`)** | **VERIFIED** | Form with amount, title, horizontal category picker, date picker, note field |
| **Budget Management Page (`BudgetsPage`)** | **VERIFIED** | Month budget overview, progress bar, category limits progress, set/edit budget dialog |
| **Profile & Settings Page (`ProfilePage`)** | **VERIFIED** | User information, currency display (VND), notifications/alerts toggles, demo logout flow, Trips entry |
| **Notifications Sheet (`NotificationsSheet`)** | **VERIFIED** | In-app notification list, unread count badge, mark-as-read and mark-all-as-read |
| **Trips & Group Budgets Prototype (`lib/features/trips/`)** | **VERIFIED (PROTOTYPE)** | `TripsPage`, `TripDetailPage`, `AddTripSheet`, `AddTripMemberDialog`, `TripController` (list, detail, creation, mock members, quota & expense allocation summary) |

## Verification & Environment Log
- `flutter --version`: Flutter 3.47.6 • channel stable • Dart 3.13.5 (Windows).
- `flutter pub get`: Ran and verified (Exit code 0).
- `flutter analyze`: **0 issues found** (ran in 1.0s).
- `flutter test`: **18 tests passed** (16 unit tests for Formatters, AiParser, Filter, Use Cases, TripController/Repo + 2 widget tests for App Launch, Login, Dashboard navigation, Profile & Trips navigation).

## Files Created & Updated for Trips Prototype
- Created: `lib/features/trips/presentation/pages/trips_page.dart`
- Created: `lib/features/trips/presentation/pages/trip_detail_page.dart`
- Created: `lib/features/trips/presentation/widgets/add_trip_sheet.dart`
- Created: `lib/features/trips/presentation/widgets/add_trip_member_dialog.dart`
- Updated: `lib/features/trips/presentation/controllers/trip_controller.dart` (deleteTrip, addMember, removeMember, findById)
- Updated: `lib/app.dart` (route registration for `AppRoutes.trips`)
- Updated: `lib/features/auth/presentation/pages/profile_page.dart` (Trips navigation tile)
- Updated: `test/unit_test.dart` (4 unit tests for TripController & MockTripRepo)
- Updated: `test/widget_test.dart` (widget test for Profile -> Trips -> Trip Detail)

## Architecture Audit Log
- **Structure**: Layered Core Domain & Data (`lib/domain/`, `lib/data/`) + Feature-Specific Presentation (`lib/features/*/presentation/`).
- **Rule Adherence**:
  - No repositories calling other repositories.
  - Multi-entity logic coordinated via domain use cases (`GetDashboardSummary`, `GetBudgetProgress`).
  - Presentation components interact solely with controllers/use cases, never directly importing raw mock data.
  - Verified no circular dependencies. Stable architecture preserved.

