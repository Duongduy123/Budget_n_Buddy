# 05 — Frontend architecture and state management

Source: `frontend/lib` (Flutter, SDK `^3.13.5`, `provider ^6.1.2`, `http`, `shared_preferences`, `flutter_secure_storage`, `fl_chart`, `image_picker`, `speech_to_text`, `local_auth`, `firebase_messaging`). Entry: `main.dart` → `BudgetBuddyApp` (`app.dart`, ~580 lines). The runtime is **API-only**: every repository is a real `Api*` implementation; mocks exist only in `frontend/test/support`.

## 1. Layers

```mermaid
flowchart TB
  subgraph Presentation["features/*/presentation"]
    PG[Pages and widgets]
    CT[ChangeNotifier controllers]
  end
  subgraph Domain["domain/"]
    UC[Use cases<br/>dashboard, budget, transaction]
    RP[Abstract repositories]
    EN[Entities]
  end
  subgraph Data["data/"]
    API[Api* repositories]
    LS[Local stores<br/>pending payments, transfers, savings goal]
  end
  subgraph Core["core/"]
    AC[ApiClient / FinancialApi<br/>CSRF, Bearer, exact JSON]
    UT[ApiFields, ExactJson, VndAmount, WriteOutcome]
    DS[Design tokens, theme, shared widgets]
  end
  PG --> CT --> UC --> RP
  CT --> RP
  API -.implements.-> RP
  API --> AC --> UT
  API --> LS
  PG --> DS
```

## 2. State management

Provider with `ChangeNotifier` controllers (no other state library). `BudgetBuddyApp` builds each repository once and registers them with `MultiProvider` as plain `Provider<…Repo>` values, then `ChangeNotifierProvider` controllers: `AuthController`, `ThemeController`, `WalletController`, `PaymentController`, `FinanceStatisticsController`, `BuddyController`, `CategoryController`, `TripController`, `GroupBudgetController`, `NotificationController`, `DashboardController`, `TransactionController`, `BudgetController`, `TemplateController`. Page-scoped controllers (`EventWorkspaceController`, `GroupWorkspaceController`, `MemberImportController`) are created by the pages that need them.

| Mechanism | Where | Purpose |
|---|---|---|
| Account lifecycle | `AuthController` + `_onAuthChanged` in `app.dart` | on sign-in each controller `activate()`s; on sign-out/switch they clear and ignore late responses (epoch/revision fencing) so one account never sees another's data |
| Authoritative refresh | `core/utils/financial_refresh.dart`, `PaymentController.onConfirmed` | after a *confirmed* write, re-read (GET only) summary, wallets, budgets, notifications, statistics; a failed refresh never replays the write |
| Unknown-write outcome | `core/utils/write_outcome.dart`, `ApiDataException.writeOutcomeUnknown` | a lost response is reported as unknown; payments recover through the same request key (`/wallet-transfers/by-request-key`), never a new key |
| Exact money | `VndAmount`, `ApiFields`, `ExactJson`, `FinancialApi` | whole-VND text validation, strict integer decoding, lossy/fractional numbers become data errors |
| In-flight sharing | selected repos/controllers | identical concurrent reads share one request (e.g. month budget); cleared on writes |
| Local persistence | `data/local/*`, `shared_preferences` | pending payment/transfer operations (actor-scoped), savings goal (device-local, not synced); the native auth token lives in `flutter_secure_storage` via `data/local/auth_token_store.dart` (not in `shared_preferences`; Web persists none) |

## 3. Navigation and shell

Named routes in `core/constants/app_routes.dart` (22 constants) resolved in `app.dart`; `HomeShell` hosts the persistent dock/header (`core/widgets/persistent_page_layout.dart`, `core/navigation/header_actions.dart`). Notification and deep-link targets are resolved by `features/notifications/presentation/notification_target.dart` (budget, group, Event, payment destinations).

## 4. Feature map

| Area | Controllers / key files |
|---|---|
| Auth/profile | `AuthController`, `api_auth_repo.dart`, `profile_page.dart` |
| Wallets and transfers | `WalletController`, `api_wallet_repo.dart` |
| Expenses and Activity | `TransactionController`, `record_expense_page.dart`, expense split selector, AI parse flows |
| Budgets | `BudgetController`, `budgets_page.dart`, category-limit editors |
| Events | `TripController`, `EventWorkspaceController`, `trip_detail_page.dart` (Golden Horizon design) |
| Standalone groups and import | `GroupBudgetController`, `GroupWorkspaceController`, `MemberImportController`, `group_detail_page.dart` |
| Debts and payments | `PaymentController`, `debts_page.dart`, `payment_page.dart`, receipt recovery stores |
| Personal Finance | `FinanceStatisticsController`, `personal_finance_page.dart` |
| Notifications and push | `NotificationController`, `PushNotificationService` |
| AI Buddy | `BuddyController`, `buddy_chat_page.dart` |

## 5. API configuration

Base URL from `--dart-define=API_BASE_URL` (`core/constants/api_constants.dart`); FE-SEC rules: send only to the configured origin, never follow redirects, one CSRF bootstrap per authentication generation, no automatic replay. Details: [10](10-authentication-authorization-csrf.md).

## 6. Status

| Item | Status |
|---|---|
| Controllers, repositories, account isolation, exact money, refresh | Implemented & verified (native tests: 756 passed, 1 baseline failure at the MVP-final run; browser smoke incl. account switch) |
| Standalone groups, member import, statistics screens | Implemented & verified (statistics/groups in browser; import UI via widget tests only) |
| Skeleton loading (`core/widgets/skeleton/skeleton.dart`), lazy tab construction, in-flight request coalescing | Implemented; request counts measured (cold boot 19 to 14), latency UNVERIFIED, see [15](15-ui-design-system-and-performance.md) |
| Avatar picker/preview/upload (`AvatarSheet`, `UserAvatar`, `ApiClient.postMultipart`) | Implemented; real upload NOT RUN, see [14](14-cloudinary-avatar-storage.md) |
| Mobile build/run | Not verified (no Android SDK; iOS not buildable on Windows), see [16](16-mobile-platform-support.md) |

## 7. Known limitations

Savings goals are local to the device; some controllers keep the unknown-write acknowledgement methods without a screen; the duplicate cold-boot reads (notifications, trips, wallets) seen at the MVP-final checkpoint were removed in the hardening track (details and remaining limits in [15](15-ui-design-system-and-performance.md)).
