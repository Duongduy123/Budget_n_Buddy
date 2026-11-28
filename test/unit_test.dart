import 'package:flutter_test/flutter_test.dart';
import 'package:budget_buddy/core/constants/formatters.dart';
import 'package:budget_buddy/core/services/ai_parser_service.dart';
import 'package:budget_buddy/data/repos/mock_transaction_repo.dart';
import 'package:budget_buddy/data/repos/mock_budget_repo.dart';
import 'package:budget_buddy/domain/entities/category.dart';
import 'package:budget_buddy/domain/entities/transaction.dart';
import 'package:budget_buddy/domain/usecases/dashboard_usecases.dart';
import 'package:budget_buddy/domain/usecases/budget_usecases.dart';
import 'package:budget_buddy/domain/usecases/transaction_usecases.dart';
import 'package:budget_buddy/data/repos/mock_trip_repo.dart';
import 'package:budget_buddy/domain/entities/trip.dart';
import 'package:budget_buddy/features/trips/presentation/controllers/trip_controller.dart';

void main() {
  group('Formatters Unit Tests', () {
    test('formatVND formats positive numbers correctly', () {
      expect(Formatters.formatVND(1000), '1.000 ₫');
      expect(Formatters.formatVND(3200000), '3.200.000 ₫');
      expect(Formatters.formatVND(45000), '45.000 ₫');
    });

    test('formatVND formats negative numbers correctly', () {
      expect(Formatters.formatVND(-50000), '-50.000 ₫');
    });

    test('formatDate and formatFullDate work reliably', () {
      final date = DateTime(2026, 10, 26);
      expect(Formatters.formatDate(date), '26/10/2026');
      expect(Formatters.formatMonth(date), '10/2026');
      expect(Formatters.formatFullDate(date), contains('26/10/2026'));
    });
  });

  group('MockAiParserService Unit Tests', () {
    final parser = MockAiParserService();

    test('parses Grab transport description correctly', () async {
      final candidates = await parser.parseExpenses('Grab đi làm 85000');
      expect(candidates.isNotEmpty, true);
      final c = candidates.first;
      expect(c.title, 'Grab');
      expect(c.categoryId, 2);
      expect(c.amount, 85000);
    });

    test('parses meal description with amount correctly', () async {
      final candidates = await parser.parseExpenses('Ăn trưa 45000');
      expect(candidates.isNotEmpty, true);
      final c = candidates.first;
      expect(c.title, 'Ăn trưa');
      expect(c.categoryId, 1);
      expect(c.amount, 45000);
    });

    test('parses coffee description correctly', () async {
      final candidates = await parser.parseExpenses('Cà phê Highlands 35000');
      expect(candidates.isNotEmpty, true);
      final c = candidates.first;
      expect(c.title, 'Cà phê');
      expect(c.categoryId, 1);
      expect(c.amount, 35000);
    });
  });

  group('SearchAndFilterTransactions Unit Tests', () {
    final filter = SearchAndFilterTransactions();
    final now = DateTime.now();
    final sampleTxs = [
      Transaction(
        id: 1,
        userId: 1,
        categoryId: 1,
        amount: 50000,
        date: DateTime(now.year, now.month, 1),
        title: 'Ăn sáng phở',
        createdAt: now,
      ),
      Transaction(
        id: 2,
        userId: 1,
        categoryId: 2,
        amount: 120000,
        date: DateTime(now.year, now.month, 2),
        title: 'Grab xe máy',
        createdAt: now,
      ),
      Transaction(
        id: 3,
        userId: 1,
        categoryId: 1,
        amount: 80000,
        date: DateTime(now.year, now.month, 3),
        title: 'Ăn tối bún bò',
        createdAt: now,
      ),
    ];

    test('filters by categoryId', () {
      final result = filter(transactions: sampleTxs, categoryId: 1);
      expect(result.length, 2);
      expect(result.every((t) => t.categoryId == 1), true);
    });

    test('filters by query', () {
      final result = filter(transactions: sampleTxs, query: 'Grab');
      expect(result.length, 1);
      expect(result.first.title, 'Grab xe máy');
    });

    test('sorts by amount descending', () {
      final result = filter(transactions: sampleTxs, sortBy: 'amount_desc');
      expect(result.first.amount, 120000);
      expect(result.last.amount, 50000);
    });
  });

  group('Dashboard and Budget Use Cases Unit Tests', () {
    late MockTransactionRepo txRepo;
    late MockBudgetRepo budgetRepo;
    late GetDashboardSummary getSummary;
    late GetBudgetProgress getBudgetProgress;

    setUp(() {
      txRepo = MockTransactionRepo();
      budgetRepo = MockBudgetRepo();
      getSummary = GetDashboardSummary(txRepo, budgetRepo);
      getBudgetProgress = GetBudgetProgress(budgetRepo, txRepo);
    });

    test('GetDashboardSummary calculates totals for demo user', () async {
      final now = DateTime.now();
      final summary = await getSummary(1, now.year, now.month);
      expect(summary.currentMonthTotal, greaterThan(0));
      expect(summary.recentTransactions.isNotEmpty, true);
      expect(summary.categoryBreakdown.isNotEmpty, true);
      expect(summary.weeklyData.isNotEmpty, true);
    });

    test('GetBudgetProgress calculates budget usage correctly', () async {
      final now = DateTime.now();
      final progress = await getBudgetProgress(1, now.year, now.month);
      expect(progress, isNotNull);
      expect(progress!.budget.totalLimit, 5000000);
      expect(progress.percentUsed, greaterThanOrEqualTo(0));
      expect(progress.categoryProgress.isNotEmpty, true);
    });
  });

  group('TripController and MockTripRepo Unit Tests', () {
    late MockTripRepo tripRepo;
    late TripController tripCtrl;

    setUp(() {
      tripRepo = MockTripRepo();
      tripCtrl = TripController(tripRepo);
    });

    test('loads seed trips for demo user', () async {
      await tripCtrl.load(1);
      expect(tripCtrl.trips.isNotEmpty, true);
      expect(tripCtrl.trips.any((t) => t.name.contains('Đà Lạt')), true);
    });

    test('adds a new trip successfully', () async {
      await tripCtrl.load(1);
      final initialCount = tripCtrl.trips.length;

      final success = await tripCtrl.addTrip(
        ownerId: 1,
        ownerName: 'Nguyễn Văn A',
        name: 'Vũng Tàu cuối tuần',
        startDate: DateTime(2026, 11, 20),
        endDate: DateTime(2026, 11, 22),
        budgetLimit: 2000000,
        description: 'Đi biển nghỉ dưỡng',
      );

      expect(success, true);
      expect(tripCtrl.trips.length, initialCount + 1);
      final added = tripCtrl.trips.first;
      expect(added.name, 'Vũng Tàu cuối tuần');
      expect(added.budgetLimit, 2000000);
      expect(added.members.length, 1);
      expect(added.members.first.name, 'Nguyễn Văn A');
      expect(added.members.first.isOwner, true);
    });

    test('adds and removes a trip member', () async {
      await tripCtrl.load(1);
      final tripId = tripCtrl.trips.first.id!;
      final initialMemberCount = tripCtrl.trips.first.members.length;

      const newMember = TripMember(
        userId: 99,
        name: 'Hoàng Văn E',
        email: 'hoangvane@example.com',
      );

      final addOk = await tripCtrl.addMember(tripId, newMember);
      expect(addOk, true);
      final updatedTrip = tripCtrl.findById(tripId);
      expect(updatedTrip!.members.length, initialMemberCount + 1);
      expect(updatedTrip.members.any((m) => m.userId == 99), true);

      // Remove the member
      final removeOk = await tripCtrl.removeMember(tripId, 99);
      expect(removeOk, true);
      final afterRemoveTrip = tripCtrl.findById(tripId);
      expect(afterRemoveTrip!.members.length, initialMemberCount);
      expect(afterRemoveTrip.members.any((m) => m.userId == 99), false);
    });

    test('deletes a trip', () async {
      await tripCtrl.load(1);
      final tripToDelete = tripCtrl.trips.first;
      final initialCount = tripCtrl.trips.length;

      final ok = await tripCtrl.deleteTrip(tripToDelete.id!);
      expect(ok, true);
      expect(tripCtrl.trips.length, initialCount - 1);
      expect(tripCtrl.findById(tripToDelete.id!), isNull);
    });
  });

  group('Category Identity & Fallback Regression Tests', () {
    test('Category.resolve preserves genuine category ID and does not forge fallback 8', () {
      final known = Category.resolve(1);
      expect(known, isNotNull);
      expect(known!.id, 1);
      expect(known.name, 'Ăn uống');

      final customCategory = Category.resolve(99);
      expect(customCategory, isNotNull);
      expect(customCategory!.id, 99);
      expect(customCategory.name, 'Danh mục #99');

      final unassigned = Category.resolve(null);
      expect(unassigned, isNull);

      final invalidId = Category.resolve(-1);
      expect(invalidId, isNull);
    });

    test('AiParserService produces nullable categoryId for ambiguous input without forging ID 8', () async {
      final parser = MockAiParserService();
      final results = await parser.parseExpenses('150000 đồng');
      expect(results.isNotEmpty, true);
      final item = results.first;
      expect(item.categoryId, isNull);
      expect(item.isUncertain, true);
    });

    test('Category spending JSON object with String keys safely deserializes to Integer keys', () {
      final rawMap = <String, dynamic>{
        '1': 50000,
        '2': 120000,
        'not_a_number': 99999,
      };

      final parsed = <int, int>{};
      rawMap.forEach((k, v) {
        final catId = int.tryParse(k);
        if (catId != null && v is num) {
          parsed[catId] = v.toInt();
        }
      });

      expect(parsed.length, 2);
      expect(parsed[1], 50000);
      expect(parsed[2], 120000);
      expect(parsed.containsKey(99), false);
    });
  });
}
