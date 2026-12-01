import 'package:budget_buddy/domain/entities/user.dart';
import 'package:budget_buddy/domain/entities/transaction.dart';
import 'package:budget_buddy/domain/entities/budget.dart';
import 'package:budget_buddy/domain/entities/notification_item.dart';
import 'package:budget_buddy/domain/entities/trip.dart';
import 'package:budget_buddy/domain/entities/activity_template.dart';

/// Single centralized source of seeded mock data for Budget&Buddy.
/// All mock repositories draw from this class.
class MockData {
  MockData._();

  static int _nextTxId = 1;

  // ─── Users ────────────────────────────────────────────────────────────────

  static final User demoUser = User(
    id: 1,
    name: 'Nguyễn Văn A',
    email: 'demo@budgetbuddy.vn',
    currency: 'VND',
    notificationsEnabled: true,
    budgetAlertsEnabled: true,
    createdAt: DateTime(2024, 1, 15),
  );

  static final User testUser = User(
    id: 2,
    name: 'Trần Thị B',
    email: 'test@budgetbuddy.vn',
    currency: 'VND',
    notificationsEnabled: false,
    budgetAlertsEnabled: true,
    createdAt: DateTime(2024, 3, 1),
  );

  // Registered users for mock auth (email -> password mapping)
  static final Map<String, Map<String, dynamic>> registeredUsers = {
    'demo@budgetbuddy.vn': {'password': 'demo123', 'user': demoUser},
    'test@budgetbuddy.vn': {'password': 'test123', 'user': testUser},
  };

  // ─── Transactions ─────────────────────────────────────────────────────────

  static List<Transaction> get seedTransactions {
    final now = DateTime.now();
    const userId = 1;

    return [
      // Current month - ~3.2M VND
      _tx(userId, 1, 45000, DateTime(now.year, now.month, now.day - 1), 'Grab'),
      _tx(userId, 1, 60000, DateTime(now.year, now.month, now.day - 1), 'Ăn trưa văn phòng'),
      _tx(userId, 1, 30000, DateTime(now.year, now.month, now.day - 1), 'Cà phê'),
      _tx(userId, 2, 85000, DateTime(now.year, now.month, now.day - 2), 'Xăng xe'),
      _tx(userId, 1, 120000, DateTime(now.year, now.month, now.day - 2), 'Ăn tối gia đình', note: 'Nhà hàng Phở Hà Nội'),
      _tx(userId, 3, 350000, DateTime(now.year, now.month, now.day - 3), 'Mua quần áo', note: 'Uniqlo'),
      _tx(userId, 9, 280000, DateTime(now.year, now.month, now.day - 4), 'Siêu thị VinMart'),
      _tx(userId, 4, 150000, DateTime(now.year, now.month, now.day - 5), 'Xem phim', note: 'CGV'),
      _tx(userId, 5, 320000, DateTime(now.year, now.month, now.day - 6), 'Hóa đơn điện'),
      _tx(userId, 5, 180000, DateTime(now.year, now.month, now.day - 7), 'Internet FPT'),
      _tx(userId, 1, 55000, DateTime(now.year, now.month, now.day - 7), 'Bún bò'),
      _tx(userId, 2, 120000, DateTime(now.year, now.month, now.day - 8), 'Grab đi làm'),
      _tx(userId, 7, 500000, DateTime(now.year, now.month, now.day - 9), 'Sách học lập trình'),
      _tx(userId, 6, 250000, DateTime(now.year, now.month, now.day - 10), 'Khám bệnh', note: 'Phòng khám đa khoa'),
      _tx(userId, 1, 40000, DateTime(now.year, now.month, now.day - 10), 'Trà sữa'),
      _tx(userId, 3, 220000, DateTime(now.year, now.month, now.day - 12), 'Mỹ phẩm'),
      _tx(userId, 1, 75000, DateTime(now.year, now.month, now.day - 13), 'Ăn trưa'),
      _tx(userId, 2, 55000, DateTime(now.year, now.month, now.day - 14), 'Taxi'),
      _tx(userId, 9, 190000, DateTime(now.year, now.month, now.day - 15), 'Rau củ quả'),
      _tx(userId, 4, 250000, DateTime(now.year, now.month, now.day - 16), 'Spotify Premium', note: '3 tháng'),

      // September 2026 (last month) - ~5.1M VND
      _tx(userId, 1, 80000, DateTime(now.year, now.month - 1, 28), 'Ăn tối'),
      _tx(userId, 2, 150000, DateTime(now.year, now.month - 1, 27), 'Xăng xe'),
      _tx(userId, 10, 2500000, DateTime(now.year, now.month - 1, 25), 'Tiền thuê nhà'),
      _tx(userId, 9, 350000, DateTime(now.year, now.month - 1, 22), 'Siêu thị'),
      _tx(userId, 3, 480000, DateTime(now.year, now.month - 1, 20), 'Mua sắm online'),
      _tx(userId, 5, 290000, DateTime(now.year, now.month - 1, 18), 'Điện nước'),
      _tx(userId, 1, 95000, DateTime(now.year, now.month - 1, 15), 'Ăn uống'),
      _tx(userId, 4, 180000, DateTime(now.year, now.month - 1, 12), 'Game online'),
      _tx(userId, 6, 380000, DateTime(now.year, now.month - 1, 10), 'Mua thuốc'),

      // August 2026 - ~4.5M VND
      _tx(userId, 10, 2500000, DateTime(now.year, now.month - 2, 25), 'Tiền thuê nhà'),
      _tx(userId, 1, 650000, DateTime(now.year, now.month - 2, 20), 'Chi tiêu ăn uống'),
      _tx(userId, 2, 280000, DateTime(now.year, now.month - 2, 15), 'Di chuyển'),
      _tx(userId, 3, 720000, DateTime(now.year, now.month - 2, 10), 'Mua sắm'),
      _tx(userId, 5, 350000, DateTime(now.year, now.month - 2, 5), 'Tiền tiện ích'),
    ];
  }

  static Transaction _tx(
    int userId,
    int categoryId,
    int amount,
    DateTime date,
    String title, {
    String? note,
    String? paymentMethod,
  }) {
    final now = DateTime.now();
    return Transaction(
      id: _nextTxId++,
      userId: userId,
      categoryId: categoryId,
      amount: amount,
      date: date,
      title: title,
      note: note,
      paymentMethod: paymentMethod,
      createdAt: now,
    );
  }

  // ─── Budgets ──────────────────────────────────────────────────────────────

  static List<Budget> get seedBudgets {
    final now = DateTime.now();
    const userId = 1;

    return [
      // Current month budget
      Budget(
        id: 1,
        userId: userId,
        year: now.year,
        month: now.month,
        totalLimit: 5000000, // 5M VND
        categoryLimits: const [
          CategoryBudgetLimit(budgetId: 1, categoryId: 1, limit: 1500000),
          CategoryBudgetLimit(budgetId: 1, categoryId: 2, limit: 500000),
          CategoryBudgetLimit(budgetId: 1, categoryId: 3, limit: 800000),
          CategoryBudgetLimit(budgetId: 1, categoryId: 4, limit: 400000),
          CategoryBudgetLimit(budgetId: 1, categoryId: 5, limit: 600000),
        ],
        createdAt: DateTime(now.year, now.month, 1),
      ),
      // Last month budget
      Budget(
        id: 2,
        userId: userId,
        year: now.month == 1 ? now.year - 1 : now.year,
        month: now.month == 1 ? 12 : now.month - 1,
        totalLimit: 6000000, // 6M VND
        categoryLimits: const [],
        createdAt: DateTime(now.month == 1 ? now.year - 1 : now.year, now.month == 1 ? 12 : now.month - 1, 1),
      ),
    ];
  }

  // ─── Notifications ────────────────────────────────────────────────────────

  static List<NotificationItem> get seedNotifications {
    final now = DateTime.now();
    return [
      NotificationItem(
        id: 1,
        title: 'Tổng kết tháng ${now.month - 1}',
        message: 'Bạn đã chi tiêu 5.115.000 ₫ trong tháng trước. Dưới ngân sách đề ra!',
        createdAt: DateTime(now.year, now.month, 1),
        isRead: false,
        type: NotificationType.monthlySummary,
      ),
      NotificationItem(
        id: 2,
        title: 'Cảnh báo ngân sách Ăn uống',
        message: 'Bạn đã sử dụng 82% ngân sách ăn uống tháng này. Hãy cẩn thận!',
        createdAt: DateTime(now.year, now.month, now.day - 1),
        isRead: false,
        type: NotificationType.budgetAlert,
      ),
      NotificationItem(
        id: 3,
        title: 'Nhắc nhở chi tiêu',
        message: 'Đừng quên ghi lại chi tiêu hôm nay nhé!',
        createdAt: DateTime(now.year, now.month, now.day - 3),
        isRead: true,
        type: NotificationType.system,
      ),
      NotificationItem(
        id: 4,
        title: 'Budget&Buddy chào mừng bạn!',
        message: 'Bắt đầu quản lý tài chính thông minh ngay hôm nay. Hãy thiết lập ngân sách tháng của bạn.',
        createdAt: DateTime(2024, 1, 15),
        isRead: true,
        type: NotificationType.system,
      ),
    ];
  }

  // ─── Trips ────────────────────────────────────────────────────────────────

  static List<Trip> get seedTrips {
    const userId = 1;
    return [
      Trip(
        id: 1,
        name: 'Đà Lạt tháng 12',
        ownerId: userId,
        startDate: DateTime(2026, 12, 20),
        endDate: DateTime(2026, 12, 25),
        budgetLimit: 5000000,
        description: 'Chuyến du lịch cuối năm đến Đà Lạt',
        members: const [
          TripMember(userId: userId, name: 'Nguyễn Văn A', isOwner: true),
          TripMember(userId: 101, name: 'Lê Văn C', email: 'levanc@example.com'),
          TripMember(userId: 102, name: 'Phạm Thị D', email: 'phamthid@example.com'),
        ],
        createdAt: DateTime(2026, 10, 1),
      ),
      Trip(
        id: 2,
        name: 'Hà Nội thăm bạn bè',
        ownerId: userId,
        startDate: DateTime(2026, 11, 10),
        endDate: DateTime(2026, 11, 13),
        budgetLimit: 3000000,
        members: const [
          TripMember(userId: userId, name: 'Nguyễn Văn A', isOwner: true),
        ],
        createdAt: DateTime(2026, 10, 5),
      ),
    ];
  }

  // ─── Activity Templates ───────────────────────────────────────────────────

  static const List<ActivityTemplate> activityTemplates = [
    ActivityTemplate(
      id: 1,
      name: 'Cà phê buổi sáng',
      categoryId: 1,
      suggestedAmount: 35000,
      description: 'Cà phê uống mỗi sáng',
      emoji: '☕',
    ),
    ActivityTemplate(
      id: 2,
      name: 'Grab đi làm',
      categoryId: 2,
      suggestedAmount: 50000,
      description: 'Di chuyển bằng Grab',
      emoji: '🚗',
    ),
    ActivityTemplate(
      id: 3,
      name: 'Ăn trưa văn phòng',
      categoryId: 1,
      suggestedAmount: 60000,
      description: 'Ăn trưa hàng ngày',
      emoji: '🍜',
    ),
    ActivityTemplate(
      id: 4,
      name: 'Xem phim',
      categoryId: 4,
      suggestedAmount: 150000,
      description: 'Rạp chiếu phim',
      emoji: '🎬',
    ),
    ActivityTemplate(
      id: 5,
      name: 'Siêu thị cuối tuần',
      categoryId: 9,
      suggestedAmount: 300000,
      description: 'Mua thực phẩm hàng tuần',
      emoji: '🛒',
    ),
    ActivityTemplate(
      id: 6,
      name: 'Phòng gym',
      categoryId: 6,
      suggestedAmount: 200000,
      description: 'Tập thể dục',
      emoji: '💪',
    ),
    ActivityTemplate(
      id: 7,
      name: 'Gói Spotify / Netflix',
      categoryId: 4,
      suggestedAmount: 65000,
      description: 'Đăng ký dịch vụ giải trí',
      emoji: '🎵',
    ),
    ActivityTemplate(
      id: 8,
      name: 'Tiền thuê nhà',
      categoryId: 10,
      suggestedAmount: 2500000,
      description: 'Thanh toán tiền nhà hàng tháng',
      emoji: '🏠',
    ),
  ];
}
