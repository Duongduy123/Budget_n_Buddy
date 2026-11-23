# Budget&Buddy — Specification & Architecture Plan

## 1. Project Overview
Budget&Buddy is an offline-first personal expense and budgeting application built with Flutter/Dart. It empowers users to monitor spending, set monthly and category budgets, and record transactions using both manual input and Vietnamese/English natural-language parsing.

## 2. Core Functional Requirements (MVP)
- **FR1: Authentication & Profile Management**
  - Email/password login and registration.
  - One-click "Demo" mode with pre-seeded Vietnamese data.
  - User profile with notification preferences and currency display (VND).
- **FR2: Natural-Language Expense Input**
  - Quick text input (e.g. "ăn trưa 45k", "Grab đi làm 120000").
  - Rule-based mock AI parser extracting amount, category, date, and description.
  - Review, edit, and confirmation sheet before committing transactions.
- **FR3: AI-Assisted Categorization**
  - Smart keyword and category mapping (Food, Transport, Shopping, Groceries, Entertainment, Utilities, Education, Healthcare, Housing, Other).
  - Fallback to "Khác" with uncertainty flag if ambiguous.
- **FR4: Manual Transaction Management**
  - Full CRUD operations: create, read, update, delete transactions.
  - Filtering by category, search by note/title, and date-range filtering.
  - Sorting by date or amount.
- **FR5: Monthly Budgets & Category Limits**
  - Set overall monthly spending budget.
  - Optional category-specific budget limits.
  - Visual progress tracking, warning thresholds (≥80% warning, >100% exceeded).
- **FR6: Dashboard & Spending Visualization**
  - Greeting header with notification shortcut.
  - Month switcher (past/current months).
  - Monthly budget summary card (total spent, limit, remaining, progress).
  - Weekly spending chart/breakdown.
  - Category spending breakdown with progress and visual chips.
  - Recent transactions list with quick navigation.

## 3. Architecture & Dependency Rules
- **State Management**: Provider (`ChangeNotifier` controllers).
- **Layered Structure (Reconciled)**:
  - `lib/core/`: Constants, formatters, theme, reusable widgets, mock seed data, parser services.
  - `lib/domain/`: Entities (`User`, `Transaction`, `Budget`, `Trip`, `NotificationItem`, `ActivityTemplate`), repository interfaces, use cases (`GetDashboardSummary`, `GetMonthlyTrend`, `GetBudgetProgress`, `Transaction` usecases).
  - `lib/data/`: In-memory mock repository implementations (`MockAuthRepo`, `MockTransactionRepo`, `MockBudgetRepo`, `MockNotificationRepo`, `MockTripRepo`).
  - `lib/features/<feature>/presentation/`: Feature-specific controllers, pages, sheets, and widgets (`auth`, `dashboard`, `transactions`, `budgets`, `notifications`, `trips`).
- **Rationale for Shared Domain/Data**:
  - The shared `lib/domain/` and `lib/data/` structure avoids cross-feature circular dependencies (e.g. Dashboard coordinating both Transactions and Budgets).
  - Presentation layers are organized feature-first, keeping controllers and UI components modular.
- **Dependency Rules**:
  1. Presentation pages interact with controllers/use cases, never directly importing raw mock data.
  2. Repositories do not call other repositories.
  3. Cross-aggregate coordination (e.g. calculating dashboard budget vs spending) occurs inside domain use cases (`GetDashboardSummary`, `GetBudgetProgress`).
  4. Single source of truth for in-memory data during session lifecycle.

## 4. Design Direction
- Primary Green: `#2E9B67`
- Dark Green: `#217A51`
- Primary Light: `#E8F5EC`
- Background: `#F7F9F7`
- Surface: `#FFFFFF`
- Modern typography, rounded cards (16px), subtle shadows, clear status colors (Orange for near-limit, Red for exceeded).

## 5. Implementation Status & Roadmap
- **Phase 1: Core Setup & Auth**: Models, repositories, use cases, auth pages & demo mode. (VERIFIED COMPLETE)
- **Phase 2: App Shell & Dashboard**: `HomeShell` 4-tab bar + FAB, greeting, month switcher, summary card, weekly chart, category breakdown, recent transactions. (VERIFIED COMPLETE)
- **Phase 3: Transactions UI**: Search, category filters, swipe-to-delete with undo, tap-to-edit, manual add sheet. (VERIFIED COMPLETE)
- **Phase 4: Natural-Language Expense Input**: Rule-based mock Vietnamese/English NLP parser, candidate preview, editing, and confirmation. (VERIFIED COMPLETE)
- **Phase 5: Budget Management**: Monthly budget setup dialog, category limit tracking, warning thresholds (≥80%, >100%). (VERIFIED COMPLETE)
- **Phase 6: Profile & Notifications**: User settings, notifications sheet, unread badges, toggle switches. (VERIFIED COMPLETE)
- **Phase 7 (Future Scope Prototype)**: Trips & Group Budgets prototype (`TripsPage`, `TripDetailPage`, `AddTripSheet`, `AddTripMemberDialog`, mock member management, budget limit display, and trip expense allocation summary). (VERIFIED PROTOTYPE COMPLETE)
- **Phase 8 (Future Scope Post-MVP)**: Activity & Expense Templates, advanced monthly trends/reports, optional persistent storage. (PLANNED)
