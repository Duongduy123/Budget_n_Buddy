# CHANGES — gộp tính năng Branch A vào Branch B

## File MỚI (không có trong B)
**Backend** (`backend/src/main/…`)
- `resources/db/migration/V6__savings_goals.sql`, `V7__trip_expenses.sql`
- `java/com/budgetbuddy/entity/`: `SavingsGoalEntity`, `TripExpenseEntity`
- `repository/`: `SavingsGoalRepository`, `TripExpenseRepository`
- `dto/`: `SavingsGoalDto`, `SavingsGoalRequest`, `AmountRequest`, `TripExpenseDto`, `TripExpenseRequest`, `SplitSummaryDto`
- `service/`: `CurrentUserResolver`, `SavingsGoalService`, `SplitCalculator`, `TripExpenseService`
- `controller/`: `SavingsGoalController`, `TripExpenseController`
- Test: `backend/src/test/java/com/budgetbuddy/SplitCalculatorTest.java`

**Frontend** (`frontend/lib/…`)
- `domain/entities/`: `savings_goal.dart`, `trip_split.dart`
- `domain/repos/`: `savings_goal_repo.dart`, `trip_expense_repo.dart`
- `data/repos/`: `api_/mock_savings_goal_repo.dart`, `api_/mock_trip_expense_repo.dart`
- `features/savings/…`: controller, `savings_goals_page.dart`, `add_goal_sheet.dart`, `deposit_withdraw_dialog.dart`
- `features/trips/…`: `trip_expense_controller.dart`, `trip_expenses_page.dart`, widgets `add_trip_expense_sheet`, `settlement_sheet`, `receipt_viewer_dialog`

## File CỦA B được SỬA (tối thiểu, chỉ nối dây / sửa lỗi)
| File | Thay đổi |
|---|---|
| `frontend/lib/app.dart` | tạo + đăng ký 2 provider mới, `clear()` khi đăng xuất, `dispose()` |
| `frontend/lib/features/auth/presentation/pages/profile_page.dart` | thêm 1 mục "Mục tiêu tiết kiệm" |
| `frontend/lib/features/trips/presentation/pages/trip_detail_page.dart` | thêm nút mở `TripExpensesPage` |
| `frontend/lib/core/theme/app_theme.dart` | `minimumSize` `Size(double.infinity, 52)` → `Size(64, 52)` (2 chỗ) — sửa lỗi BoxConstraints vô hạn |
| `frontend/lib/core/widgets/app_button.dart` | `width: width` → `width: width ?? double.infinity` (2 chỗ) — giữ nút full-width như trước |

Không sửa: V1–V5, entity/service/controller/repo hiện có của B, SecurityConfig, AI Buddy, alert/push.
