# Budget&Buddy

**Budget&Buddy** is an offline-first personal expense tracking and budgeting application built with Flutter and Dart. It helps users record daily expenses, organize transactions, manage monthly budgets, and understand their spending habits through interactive dashboards and visual reports.

The application currently uses mock authentication, in-memory repositories, and a rule-based natural-language expense parser. It is designed to demonstrate the core product experience without requiring a production backend or external AI API keys.

## Table of Contents

- [Features](#features)
- [Technology Stack](#technology-stack)
- [Architecture](#architecture)
- [Prerequisites](#prerequisites)
- [Installation](#installation)
- [Running the Application](#running-the-application)
- [Testing and Code Analysis](#testing-and-code-analysis)
- [Project Structure](#project-structure)
- [Current Limitations](#current-limitations)
- [Roadmap](#roadmap)

## Features

### MVP Features

The MVP consists of six core functional requirements.

#### FR1 — Authentication and Profile Management

- Login and registration screens.
- Demo mode with pre-seeded sample data.
- User profile and account information.
- Profile settings, currency display, and notification preferences.
- Demo sign-out flow.

> Authentication is currently simulated. The application does not provide production-grade identity verification or password security.

#### FR2 — Natural-Language Expense Input

- Enter expenses using natural-language descriptions in Vietnamese or English.
- Review structured expense candidates before saving.
- Edit extracted amounts, categories, and transaction details.
- Confirm or cancel the proposed transactions.

Example:

`Hôm nay tôi đi Grab hết 45.000 đồng, ăn trưa 60.000 đồng và mua cà phê 30.000 đồng.`

#### FR3 — Expense Parsing and Categorization

- Rule-based parsing of supported expense descriptions.
- Keyword-based category suggestions.
- Extraction of amounts, descriptions, and supported date expressions.
- Fallback handling when a category cannot be confidently identified.
- Editable parsing results with explicit user confirmation.

The current parser is a mock implementation and does not call a real generative AI service.

#### FR4 — Transaction Management

- Create, view, edit, and delete transactions.
- Search by transaction title or note.
- Filter transactions by category.
- Navigate through transaction details and editing forms.
- Undo support for applicable deletion actions.
- Consistent currency and date formatting.

#### FR5 — Monthly Budgets and Category Limits

- Set and edit a monthly spending budget.
- Configure optional category-specific limits.
- View total spending, remaining budget, and utilization.
- Track category spending against individual limits.
- Display warnings when spending reaches or exceeds configured thresholds.

The application uses a warning threshold of 80% and treats spending above 100% of a budget as exceeded.

#### FR6 — Dashboard and Spending Visualization

- Personalized greeting and notification shortcut.
- Monthly period selector.
- Monthly spending and budget summary.
- Weekly spending chart.
- Category spending breakdown.
- Recent transactions.
- Quick access to expense entry and budget management.

Dashboard summaries and budget progress are calculated from the application's shared transaction and budget data.

### Additional Prototype Features

#### Trips and Group Budgets

A mock-backed prototype extends the application beyond its core MVP:

- View and create trips.
- Set trip dates and group budget limits.
- View group budget progress and expense allocation summaries.
- Display trip members.
- Add or remove mock members through the available management interface.

These interactions demonstrate a possible future group-budget experience. They do not provide production-grade collaboration, real invitations, backend authorization, or synchronized multi-user data.

#### In-App Notifications

- View notification items.
- Track unread notifications.
- Mark individual notifications as read.
- Mark all notifications as read.
- Configure available notification preferences.

Notifications are currently managed locally through mock data. Remote push delivery is not configured.

## Technology Stack

- **Framework:** Flutter
- **Language:** Dart
- **State management:** Provider and `ChangeNotifier`
- **Architecture:** Layered architecture with shared domain/data layers and feature-specific presentation layers
- **Data storage:** In-memory mock repositories
- **Formatting:** `intl` and shared currency/date formatting utilities
- **Testing:** Flutter unit tests and widget tests

Dependencies are declared in `pubspec.yaml` and resolved through Flutter's package manager.

## Architecture

The application separates reusable infrastructure, domain logic, data access, and feature-specific UI.

```text
lib/
├── main.dart
├── app.dart
├── core/
│   ├── constants/
│   ├── theme/
│   ├── widgets/
│   ├── services/
│   └── mock_data.dart
├── domain/
│   ├── entities/
│   ├── repositories/
│   └── usecases/
├── data/
│   └── repos/
└── features/
    ├── auth/
    │   └── presentation/
    ├── dashboard/
    │   └── presentation/
    ├── transactions/
    │   └── presentation/
    ├── budgets/
    │   └── presentation/
    ├── notifications/
    │   └── presentation/
    ├── profile/
    │   └── presentation/
    └── trips/
        └── presentation/
```

The structure above summarizes the intended organization. Refer to the actual project tree for exact filenames and any additional directories.

### Architectural Principles

- **Presentation:** Pages and widgets interact through controllers and use cases.
- **Domain:** Entities, repository contracts, and use cases contain reusable business rules.
- **Data:** Mock repositories implement data-access operations.
- **Core:** Shared constants, theme, formatting utilities, reusable widgets, services, and centralized seed data.
- **Single source of truth:** Transaction and budget data are shared across relevant screens during the application session.
- **Dependency boundaries:** Repositories do not call other repositories, and business services do not call other business services directly.

The architecture is designed to support future replacement of mock repositories with persistent or remote data sources.

## Prerequisites

Install the following tools before running the project:

1. **Flutter SDK**, including the Dart SDK.
2. **Git**, if cloning the repository.
3. **Antigravity IDE**, VS Code, or another compatible editor.
4. **Google Chrome**, if running the Flutter Web version.

For Android development, install Android Studio and the Android SDK. For Windows desktop development, install Visual Studio with the **Desktop development with C++** workload.

Verify the Flutter installation:

```powershell
flutter --version
flutter doctor
```

Resolve any environment issues relevant to your intended target platform.

## Installation

### 1. Clone or open the project

If cloning from a Git repository:

```powershell
git clone <repository-url>
cd budget_buddy
```

If the project is already available locally, open its root directory instead. The root directory should contain `pubspec.yaml`, `lib/`, and the platform directories.

### 2. Install dependencies

Run the following command from the project root:

```powershell
flutter pub get
```

This resolves and downloads the packages specified in `pubspec.yaml`.

### 3. Configure Flutter Web if necessary

If the project does not contain a `web/` directory and you want to run it in Chrome, add Web support to the existing project:

```powershell
flutter create --platforms=web .
```

Run this command only when Web support is missing. It adds platform scaffolding to the existing Flutter project; it is not a command to recreate the application from scratch.

## Running the Application

Run commands from the directory containing `pubspec.yaml`.

### Run on Chrome

First, check available devices:

```powershell
flutter devices
```

If Chrome is listed and Web support is configured, run:

```powershell
flutter run -d chrome
```

Flutter will build and launch the Web version in Chrome.

### Run on Android

1. Install Android Studio and the required Android SDK components.
2. Create and start an Android Virtual Device, or connect a physical Android device with USB debugging enabled.
3. Accept the Android SDK licenses if requested:

```powershell
flutter doctor --android-licenses
```

4. Check available devices and launch the application:

```powershell
flutter devices
flutter run
```

If multiple devices are available, select the intended Android device or use its device ID with `flutter run -d <device_id>`.

### Run as a Windows Desktop Application

After installing Visual Studio and its Desktop development with C++ workload:

```powershell
flutter run -d windows
```

This target requires the appropriate Windows desktop build tools.

### Development Tips

- Press `r` in the running Flutter terminal session to trigger hot reload.
- Press `R` to trigger hot restart.
- Press `q` to stop the running application.

Hot reload and hot restart are available in supported Flutter debug sessions.

## Testing and Code Analysis

Run static analysis:

```powershell
flutter analyze
```

Run all available tests:

```powershell
flutter test
```

Resolve dependencies before running tests if necessary:

```powershell
flutter pub get
```

Tests cover selected formatting utilities, expense parsing, filtering, business use cases, controllers, and widget interactions, depending on the current test suite.

Test counts and results can change as the project evolves. Always use the output from your current test run as the authoritative result.

## Project Structure

| Path | Responsibility |
|---|---|
| `lib/main.dart` | Application entry point |
| `lib/app.dart` | Application configuration, routing, theme, and dependency registration |
| `lib/core/constants/` | Shared constants, route names, and formatting utilities |
| `lib/core/theme/` | Colors, typography, and application theme |
| `lib/core/widgets/` | Reusable UI components |
| `lib/core/services/` | Shared infrastructure and mock services |
| `lib/core/mock_data.dart` | Centralized demo and seed data |
| `lib/domain/` | Entities, repository contracts, and use cases |
| `lib/data/` | Mock repository implementations |
| `lib/features/` | Feature-specific pages, controllers, and widgets |
| `test/` | Unit tests and widget tests |
| `plans/` | Requirements, progress tracking, and session handoff documents |
| `pubspec.yaml` | Flutter project metadata and dependencies |

## Current Limitations

- **Authentication:** Demo/mock authentication; no production authentication backend.
- **Data persistence:** In-memory repositories. User-created changes may be lost when the application restarts.
- **AI parsing:** Rule-based mock parser; no real OpenAI or Gemini integration.
- **Notifications:** In-app mock notifications; no configured remote push delivery.
- **Trips and group budgets:** Prototype only; no secure multi-user collaboration or backend synchronization.
- **Cloud storage:** No production cloud-storage integration.
- **External services:** No bank, merchant, or payment-provider integrations.

Do not use the current mock implementation as a production financial record system.

## Roadmap

### Phase 8 — Activity and Expense Templates

Planned enhancements include:

- Built-in expense templates such as Coffee, Lunch, Groceries, Grab Ride, subscriptions, and Gym Membership.
- Prefilling transaction forms from a selected template.
- User-created personal templates.
- Validation and tests for template selection and autofill.

Templates are intended to speed up expense entry. Selecting one must not automatically save a transaction or initiate an external payment.

### Subsequent Post-MVP Enhancements

- Advanced monthly trend comparisons and additional reports.
- Export monthly reports to CSV or PDF.
- Optional local persistence using an appropriate solution such as SQLite, Hive, or SharedPreferences.
- Replaceable backend integrations for authentication, transactions, budgets, AI parsing, and file storage.
- Real push notifications and synchronized group-budget functionality.

These items are future enhancements and should not be considered implemented until the corresponding code and behavior are verified.

---

**Budget&Buddy** is being developed incrementally. See `plans/budget-buddy.md`, `plans/PROGRESS.md`, and `plans/NEXT_SESSION.md` for current requirements, implementation status, verification results, and the next development task.

## API DOCUMENTATION
visit this link to view automated api documentation page: http://localhost:8081/swagger-ui.html
