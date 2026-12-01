# Budget&Buddy — Next Session Handoff

> Historical prototype handoff. Start new work from [PROJECT_CONTEXT](../../docs/PROJECT_CONTEXT.md), [PROJECT_STATUS](../../docs/PROJECT_STATUS.md) and [MVP_FINAL_EXTENSION_PLAN](../../docs/MVP_FINAL_EXTENSION_PLAN.md). The mock-runtime descriptions below are retained historical context, not instructions to reactivate mocks or a legacy frontend.

## Current State Summary
All core MVP requirements (FR1 to FR6) are audited, connected, and verified:
- **FR1 (Auth & Profile)**: Verified with Login, Register, Demo mode, and Profile with settings.
- **FR2 & FR3 (Natural-Language & AI Categorization)**: Verified with `AiExpenseSheet` and `MockAiParserService`.
- **FR4 (Manual Transactions)**: Verified with `TransactionsPage` (search, category filter chips, swipe-to-delete with undo, tap-to-edit) and `AddTransactionSheet`.
- **FR5 (Budgets & Category Limits)**: Verified with `BudgetsPage` and dialog to adjust limits with real-time progress calculations.
- **FR6 (Dashboard & Spending Visualization)**: Verified with `DashboardPage` displaying greeting, month switcher, monthly budget card, weekly spending breakdown chart, category breakdown, and recent transactions.
- **Shell & Navigation**: Verified with `HomeShell` featuring bottom navigation and center docked Add Expense button with AI and manual entry triggers.
- **Quality**: `flutter analyze` passes with 0 issues; all 18 widget and unit tests pass.
- **Future Scope Prototype (Phase 7 - Completed & Verified)**:
  - `TripsPage` lists upcoming and active trips with duration, group budgets, and member badges.
  - `TripDetailPage` displays group budget progress, per-person allocation, mock expense allocation summary, and member management.
  - `AddTripSheet` and `AddTripMemberDialog` provide intuitive trip creation and member management.
  - Navigation route registered in `AppRoutes.trips` and linked from `ProfilePage`.

## Single Highest-Priority Next Task: Activity & Expense Templates (Phase 8)
Implement quick pre-configured expense templates for recurring expenses (e.g., Gym, Netflix/Spotify, Lunch, Coffee, Rent):
1. **Model & Mock Data**: Inspect existing `ActivityTemplate` in `lib/domain/entities/activity_template.dart` and `MockData.activityTemplates`.
2. **Template Selection Flow**:
   - Provide a template selector sheet or quick-apply row in `AddTransactionSheet` or as a shortcut.
   - One-tap auto-fill of title, suggested amount, category, and notes into transaction entry.
3. **Template Management**:
   - Allow user to view and create custom personal recurring templates.
4. **Verification**:
   - Add unit/widget tests for template selection and autofill.
   - Run `flutter analyze` and `flutter test`.

## Subsequent Future Scope (Post-Templates)
1. Monthly trend comparisons & CSV/PDF export.
2. Local persistence via SQLite / SharedPreferences across app restarts.
