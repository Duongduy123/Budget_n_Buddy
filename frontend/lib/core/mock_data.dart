import 'package:uuid/uuid.dart';
import '../domain/entities/user.dart';
import '../domain/entities/transaction.dart';
import '../domain/entities/budget.dart';
import '../domain/entities/notification_item.dart';
import '../domain/entities/trip.dart';
import '../domain/entities/activity_template.dart';

/// Single centralized source of seeded mock data for Budget&Buddy.
/// All mock repositories draw from this class.
class MockData {
  MockData._();

  static const _uuid = Uuid();

  // ─── Users ────────────────────────────────────────────────────────────────

  static final User demoUser = User(
    id: 'demo_user_001',
    name: 'Nguyễn Văn A',
    email: 'demo@budgetbuddy.vn',
    currency: 'VND',
    notificationsEnabled: true,
    budgetAlertsEnabled: true,
    createdAt: DateTime(2024, 1, 15),
  );

  static final User testUser = User(
    id: 'test_user_002',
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
    final userId = 'demo_user_001';

    return [
      // October 2026 (current month) - ~3.2M VND
      _tx(userId, 'cat_food', 45000, DateTime(now.year, now.month, now.day - 1), 'Grab'),
      _tx(userId, 'cat_food', 60000, DateTime(now.year, now.month, now.day - 1), 'Ăn trưa văn phòng'),
      _tx(userId, 'cat_food', 30000, DateTime(now.year, now.month, now.day - 1), 'Cà phê'),
      _tx(userId, 'cat_transport', 85000, DateTime(now.year, now.month, now.day - 2), 'Xăng xe'),
      _tx(userId, 'cat_food', 120000, DateTime(now.year, now.month, now.day - 2), 'Ăn tối gia đình', note: 'Nhà hàng Phở Hà Nội'),
      _tx(userId, 'cat_shopping', 350000, DateTime(now.year, now.month, now.day - 3), 'Mua quần áo', note: 'Uniqlo'),
      _tx(userId, 'cat_groceries', 280000, DateTime(now.year, now.month, now.day - 4), 'Siêu thị VinMart'),
      _tx(userId, 'cat_entertainment', 150000, DateTime(now.year, now.month, now.day - 5), 'Xem phim', note: 'CGV'),
      _tx(userId, 'cat_utilities', 320000, DateTime(now.year, now.month, now.day - 6), 'Hóa đơn điện'),
      _tx(userId, 'cat_utilities', 180000, DateTime(now.year, now.month, now.day - 7), 'Internet FPT'),
      _tx(userId, 'cat_food', 55000, DateTime(now.year, now.month, now.day - 7), 'Bún bò'),
      _tx(userId, 'cat_transport', 120000, DateTime(now.year, now.month, now.day - 8), 'Grab đi làm'),
      _tx(userId, 'cat_education', 500000, DateTime(now.year, now.month, now.day - 9), 'Sách học lập trình'),
      _tx(userId, 'cat_healthcare', 250000, DateTime(now.year, now.month, now.day - 10), 'Khám bệnh', note: 'Phòng khám đa khoa'),
      _tx(userId, 'cat_food', 40000, DateTime(now.year, now.month, now.day - 10), 'Trà sữa'),
      _tx(userId, 'cat_shopping', 220000, DateTime(now.year, now.month, now.day - 12), 'Mỹ phẩm'),
      _tx(userId, 'cat_food', 75000, DateTime(now.year, now.month, now.day - 13), 'Ăn trưa'),
      _tx(userId, 'cat_transport', 55000, DateTime(now.year, now.month, now.day - 14), 'Taxi'),
      _tx(userId, 'cat_groceries', 190000, DateTime(now.year, now.month, now.day - 15), 'Rau củ quả'),
      _tx(userId, 'cat_entertainment', 250000, DateTime(now.year, now.month, now.day - 16), 'Spotify Premium', note: '3 tháng'),

      // September 2026 (last month) - ~5.1M VND
      _tx(userId, 'cat_food', 80000, DateTime(now.year, now.month - 1, 28), 'Ăn tối'),
      _tx(userId, 'cat_transport', 150000, DateTime(now.year, now.month - 1, 27), 'Xăng xe'),
      _tx(userId, 'cat_housing', 2500000, DateTime(now.year, now.month - 1, 25), 'Tiền thuê nhà'),
      _tx(userId, 'cat_groceries', 350000, DateTime(now.year, now.month - 1, 22), 'Siêu thị'),
      _tx(userId, 'cat_shopping', 480000, DateTime(now.year, now.month - 1, 20), 'Mua sắm online'),
      _tx(userId, 'cat_utilities', 290000, DateTime(now.year, now.month - 1, 18), 'Điện nước'),
      _tx(userId, 'cat_food', 95000, DateTime(now.year, now.month - 1, 15), 'Ăn uống'),
      _tx(userId, 'cat_entertainment', 180000, DateTime(now.year, now.month - 1, 12), 'Game online'),
      _tx(userId, 'cat_healthcare', 380000, DateTime(now.year, now.month - 1, 10), 'Mua thuốc'),

      // August 2026 - ~4.5M VND
      _tx(userId, 'cat_housing', 2500000, DateTime(now.year, now.month - 2, 25), 'Tiền thuê nhà'),
      _tx(userId, 'cat_food', 650000, DateTime(now.year, now.month - 2, 20), 'Chi tiêu ăn uống'),
      _tx(userId, 'cat_transport', 280000, DateTime(now.year, now.month - 2, 15), 'Di chuyển'),
      _tx(userId, 'cat_shopping', 720000, DateTime(now.year, now.month - 2, 10), 'Mua sắm'),
      _tx(userId, 'cat_utilities', 350000, DateTime(now.year, now.month - 2, 5), 'Tiện ích'),
    ];
  }

  static Transaction _tx(
    String userId,
    String categoryId,
    int amount,
    DateTime date,
    String title, {
    String? note,
    String? paymentMethod,
  }) {
    final now = DateTime.now();
    return Transaction(
      id: _uuid.v4(),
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
    final userId = 'demo_user_001';

    return [
      // Current month budget
      Budget(
        id: 'budget_current',
        userId: userId,
        year: now.year,
        month: now.month,
        totalLimit: 5000000, // 5M VND
        categoryLimits: [
          const CategoryBudgetLimit(budgetId: 'budget_current', categoryId: 'cat_food', limit: 1500000),
          const CategoryBudgetLimit(budgetId: 'budget_current', categoryId: 'cat_transport', limit: 500000),
          const CategoryBudgetLimit(budgetId: 'budget_current', categoryId: 'cat_shopping', limit: 800000),
          const CategoryBudgetLimit(budgetId: 'budget_current', categoryId: 'cat_entertainment', limit: 400000),
          const CategoryBudgetLimit(budgetId: 'budget_current', categoryId: 'cat_utilities', limit: 600000),
        ],
        createdAt: DateTime(now.year, now.month, 1),
      ),
      // Last month budget
      Budget(
        id: 'budget_last',
        userId: userId,
        year: now.month == 1 ? now.year - 1 : now.year,
        month: now.month == 1 ? 12 : now.month - 1,
        totalLimit: 6000000, // 6M VND
        categoryLimits: [],
        createdAt: DateTime(now.month == 1 ? now.year - 1 : now.year, now.month == 1 ? 12 : now.month - 1, 1),
      ),
    ];
  }

  // ─── Notifications ────────────────────────────────────────────────────────

  static List<NotificationItem> get seedNotifications {
    final now = DateTime.now();
    return [
      NotificationItem(
        id: 'notif_001',
        title: 'Tổng kết tháng ${now.month - 1}',
        message: 'Bạn đã chi tiêu 5.115.000 ₫ trong tháng trước. Dưới ngân sách đề ra!',
        createdAt: DateTime(now.year, now.month, 1),
        isRead: false,
        type: NotificationType.monthlySummary,
      ),
      NotificationItem(
        id: 'notif_002',
        title: 'Cảnh báo ngân sách Ăn uống',
        message: 'Bạn đã sử dụng 82% ngân sách ăn uống tháng này. Hãy cẩn thận!',
        createdAt: DateTime(now.year, now.month, now.day - 1),
        isRead: false,
        type: NotificationType.budgetAlert,
      ),
      NotificationItem(
        id: 'notif_003',
        title: 'Nhắc nhở chi tiêu',
        message: 'Đừng quên ghi lại chi tiêu hôm nay nhé!',
        createdAt: DateTime(now.year, now.month, now.day - 3),
        isRead: true,
        type: NotificationType.system,
      ),
      NotificationItem(
        id: 'notif_004',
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
    final userId = 'demo_user_001';
    return [
      Trip(
        id: 'trip_001',
        name: 'Đà Lạt tháng 12',
        ownerId: userId,
        startDate: DateTime(2026, 12, 20),
        endDate: DateTime(2026, 12, 25),
        budgetLimit: 5000000,
        description: 'Chuyến du lịch cuối năm đến Đà Lạt',
        members: [
          TripMember(userId: userId, name: 'Nguyễn Văn A', isOwner: true),
          const TripMember(userId: 'friend_001', name: 'Lê Văn C', email: 'levanc@example.com'),
          const TripMember(userId: 'friend_002', name: 'Phạm Thị D', email: 'phamthid@example.com'),
        ],
        createdAt: DateTime(2026, 10, 1),
      ),
      Trip(
        id: 'trip_002',
        name: 'Hà Nội thăm bạn bè',
        ownerId: userId,
        startDate: DateTime(2026, 11, 10),
        endDate: DateTime(2026, 11, 13),
        budgetLimit: 3000000,
        members: [
          TripMember(userId: userId, name: 'Nguyễn Văn A', isOwner: true),
        ],
        createdAt: DateTime(2026, 10, 5),
      ),
    ];
  }

  // ─── Activity Templates ───────────────────────────────────────────────────

  static const List<ActivityTemplate> activityTemplates = [
    ActivityTemplate(
      id: 'tmpl_coffee',
      name: 'Cà phê buổi sáng',
      categoryId: 'cat_food',
      suggestedAmount: 35000,
      description: 'Cà phê uống mỗi sáng',
      emoji: '☕',
    ),
    ActivityTemplate(
      id: 'tmpl_grab',
      name: 'Grab đi làm',
      categoryId: 'cat_transport',
      suggestedAmount: 50000,
      description: 'Di chuyển bằng Grab',
      emoji: '🚗',
    ),
    ActivityTemplate(
      id: 'tmpl_lunch',
      name: 'Ăn trưa văn phòng',
      categoryId: 'cat_food',
      suggestedAmount: 60000,
      description: 'Ăn trưa hàng ngày',
      emoji: '🍜',
    ),
    ActivityTemplate(
      id: 'tmpl_movie',
      name: 'Xem phim',
      categoryId: 'cat_entertainment',
      suggestedAmount: 150000,
      description: 'Rạp chiếu phim',
      emoji: '🎬',
    ),
    ActivityTemplate(
      id: 'tmpl_grocery',
      name: 'Siêu thị cuối tuần',
      categoryId: 'cat_groceries',
      suggestedAmount: 300000,
      description: 'Mua thực phẩm hàng tuần',
      emoji: '🛒',
    ),
    ActivityTemplate(
      id: 'tmpl_gym',
      name: 'Phòng gym',
      categoryId: 'cat_healthcare',
      suggestedAmount: 200000,
      description: 'Tập thể dục',
      emoji: '💪',
    ),
    ActivityTemplate(
      id: 'tmpl_spotify',
      name: 'Gói Spotify / Netflix',
      categoryId: 'cat_entertainment',
      suggestedAmount: 65000,
      description: 'Đăng ký dịch vụ giải trí',
      emoji: '🎵',
    ),
    ActivityTemplate(
      id: 'tmpl_rent',
      name: 'Tiền thuê nhà',
      categoryId: 'cat_housing',
      suggestedAmount: 2500000,
      description: 'Thanh toán tiền nhà hàng tháng',
      emoji: '🏠',
    ),
  ];
}
