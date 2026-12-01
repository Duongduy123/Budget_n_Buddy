import 'package:budget_buddy/domain/entities/expense_allocation.dart';
import 'package:budget_buddy/data/repos/api_template_repo.dart';
import 'package:budget_buddy/data/repos/api_wallet_repo.dart';
import 'package:budget_buddy/data/repos/api_notification_repo.dart';
import 'package:budget_buddy/data/repos/api_category_repo.dart';
import 'package:budget_buddy/data/repos/api_budget_repo.dart';
import 'package:budget_buddy/data/repos/api_transaction_repo.dart';
import 'package:budget_buddy/domain/repos/template_repo.dart';
import 'package:budget_buddy/domain/repos/wallet_repo.dart';
import 'package:budget_buddy/domain/repos/notification_repo.dart';
import 'package:budget_buddy/domain/repos/category_repo.dart';
import 'package:budget_buddy/domain/repos/budget_repo.dart';
import 'package:budget_buddy/domain/repos/transaction_repo.dart';
import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:budget_buddy/app.dart';
import 'package:budget_buddy/core/services/api_client.dart';
import 'package:budget_buddy/data/repos/api_trip_repo.dart';
import 'support/mock_auth_repo.dart';
import 'package:budget_buddy/domain/entities/budget.dart';
import 'package:budget_buddy/domain/entities/transaction.dart';
import 'package:budget_buddy/domain/entities/trip.dart';
import 'package:budget_buddy/domain/repos/trip_repo.dart';
import 'package:budget_buddy/features/trips/presentation/controllers/trip_controller.dart';
import 'package:provider/provider.dart';

/// In-memory mock HTTP client for testing API endpoints and payloads.
class MockHttpClient extends http.BaseClient {
  final Future<http.Response> Function(http.Request request) handler;

  MockHttpClient(this.handler);

  @override
  Future<http.StreamedResponse> send(http.BaseRequest request) async {
    final bodyBytes = await request.finalize().toBytes();
    final httpRequest = http.Request(request.method, request.url)
      ..headers.addAll(request.headers);
    if (bodyBytes.isNotEmpty) {
      httpRequest.bodyBytes = bodyBytes;
    }
    final response = await handler(httpRequest);
    return http.StreamedResponse(
      Stream.value(response.bodyBytes),
      response.statusCode,
      headers: response.headers,
    );
  }
}

/// Fake repository for simulating latency and race conditions in TripController.
class FakeTripRepo implements TripRepo {
  int delayMs = 0;
  List<Trip> currentResult = [];
  bool shouldThrow = false;
  int getTripsCallCount = 0;

  @override
  Future<List<Trip>> getTrips(int userId) async {
    getTripsCallCount++;
    final result = List<Trip>.from(currentResult);
    if (delayMs > 0) {
      await Future.delayed(Duration(milliseconds: delayMs));
    }
    if (shouldThrow) {
      throw Exception('Server unreachable');
    }
    return result;
  }

  @override
  Future<Trip?> getTripById(int id) async => currentResult.cast<Trip?>().firstWhere((t) => t?.id == id, orElse: () => null);

  @override
  Future<Trip> addTrip(Trip trip) async => trip;

  @override
  Future<Trip> updateTrip(Trip trip) async => trip;

  @override
  Future<void> deleteTrip(int id) async {}

  @override
  Future<void> addMember(int tripId, TripMember member) async {}

  @override
  Future<void> removeMember(int tripId, int userId) async {}

  @override
  Future<void> updateBudgetLimit(int tripId, int? totalLimit) async {}

  @override
  Future<void> addMemberByEmail(int tripId, String email) async {}

  @override
  Future<List<TripMember>> getMembers(int tripId) async => const [];

  @override
  Future<List<CategoryBudgetLimit>> getGroupCategoryLimits(int tripId) async => const [];

  @override
  Future<void> setGroupCategoryLimit(int tripId, int categoryId, int limit) async {}

  @override
  Future<void> deleteGroupCategoryLimit(int tripId, int categoryId) async {}

  @override
  Future<void> attachTransaction(int tripId, int transactionId) async {}

  @override
  Future<void> detachTransaction(int tripId, int transactionId) async {}

  @override
  Future<void> leaveTrip(int tripId) async {}

  @override
  Future<List<Transaction>?> getEventTransactions(int tripId) async => null;

  @override
  Future<List<EventMemberSummary>?> getMemberSummaries(int tripId) async =>
      null;

  @override
  Future<EventSummary?> getEventSummary(int groupBudgetId) async => null;

  @override
  Future<List<ExpenseSplitShare>?> getTransactionSplits(int g, int t) async =>
      null;
}

void main() {
  group('Trip & TripMember JSON Deserialization & Serialization Tests', () {
    test('parses full backend TripDto JSON correctly', () {
      final json = {
        'id': 10,
        'name': 'Đà Lạt Mùa Đông',
        'createdBy': 42,
        'startDate': '2026-12-20',
        'endDate': '2026-12-25',
        'groupBudgetId': 5,
        'createdAt': '2026-11-01T10:00:00Z',
      };

      final trip = Trip.fromJson(
        json,
        budgetLimit: 7500000,
        members: const [
          TripMember(userId: 42, name: 'Nguyễn Văn A', isOwner: true),
          TripMember(userId: 43, name: 'Trần Thị B', isOwner: false),
        ],
      );

      expect(trip.id, 10);
      expect(trip.name, 'Đà Lạt Mùa Đông');
      expect(trip.ownerId, 42);
      expect(trip.startDate, DateTime(2026, 12, 20));
      expect(trip.endDate, DateTime(2026, 12, 25));
      expect(trip.budgetLimit, 7500000);
      expect(trip.groupBudgetId, 5);
      expect(trip.members.length, 2);
      expect(trip.members.first.isOwner, isTrue);
      expect(trip.members.last.isOwner, isFalse);
    });

    test('handles valid endDate and nullable budgetLimit (tracking-only mode)', () {
      final json = {
        'id': 11,
        'name': 'Chuyến đi ngắn hạn',
        'createdBy': 1,
        'startDate': '2026-11-15',
        'endDate': '2026-11-18',
        'groupBudgetId': 6,
      };

      final trip = Trip.fromJson(json);

      expect(trip.id, 11);
      expect(trip.endDate, DateTime(2026, 11, 18));
      expect(trip.budgetLimit, isNull);
      expect(trip.members, isEmpty);
    });

    test('Trip.fromJson strictly rejects missing or null endDate', () {
      final json = {
        'id': 11,
        'name': 'Chuyến đi ngắn hạn',
        'createdBy': 1,
        'startDate': '2026-11-15',
        'endDate': null,
      };

      expect(() => Trip.fromJson(json), throwsFormatException);
    });

    test('Trip.fromJson strictly rejects endDate earlier than startDate', () {
      final json = {
        'id': 11,
        'name': 'Chuyến đi ngắn hạn',
        'createdBy': 1,
        'startDate': '2026-11-15',
        'endDate': '2026-11-10',
      };

      expect(() => Trip.fromJson(json), throwsFormatException);
    });

    test('Trip.fromJson strictly rejects decimal IDs, decimal amounts, and non-positive IDs', () {
      final base = {
        'name': 'Test Trip',
        'createdBy': 1,
        'startDate': '2026-11-15',
        'endDate': '2026-11-18',
      };

      // Decimal ID
      expect(() => Trip.fromJson({...base, 'id': 10.5}), throwsFormatException);
      // String ID
      expect(() => Trip.fromJson({...base, 'id': "10"}), throwsFormatException);
      // Non-positive ID
      expect(() => Trip.fromJson({...base, 'id': 0}), throwsFormatException);
      expect(() => Trip.fromJson({...base, 'id': -1}), throwsFormatException);

      // Decimal createdBy/ownerId
      expect(() => Trip.fromJson({...base, 'createdBy': 1.5}), throwsFormatException);
      // String createdBy/ownerId
      expect(() => Trip.fromJson({...base, 'createdBy': "1"}), throwsFormatException);
      // Non-positive createdBy
      expect(() => Trip.fromJson({...base, 'createdBy': 0}), throwsFormatException);

      // Decimal totalLimit / budgetLimit
      expect(() => Trip.fromJson({...base, 'id': 1, 'totalLimit': 500000.5}), throwsFormatException);
      // String totalLimit
      expect(() => Trip.fromJson({...base, 'id': 1, 'totalLimit': "500000"}), throwsFormatException);
      // Non-positive totalLimit
      expect(() => Trip.fromJson({...base, 'id': 1, 'totalLimit': 0}), throwsFormatException);
      expect(() => Trip.fromJson({...base, 'id': 1, 'totalLimit': -100}), throwsFormatException);

      // Decimal groupBudgetId
      expect(() => Trip.fromJson({...base, 'id': 1, 'groupBudgetId': 2.5}), throwsFormatException);
    });

    test('TripMember.fromJson strictly rejects decimal, string, and non-positive userIds', () {
      final base = {'name': 'User A', 'role': 'MEMBER'};

      expect(() => TripMember.fromJson({...base, 'userId': 5.5}), throwsFormatException);
      expect(() => TripMember.fromJson({...base, 'userId': "5"}), throwsFormatException);
      expect(() => TripMember.fromJson({...base, 'userId': 0}), throwsFormatException);
      expect(() => TripMember.fromJson({...base, 'userId': -5}), throwsFormatException);
      expect(() => TripMember.fromJson({...base, 'userId': 5, 'groupBudgetId': 3.5}), throwsFormatException);
    });

    test('Trip.toJson serializes dates in YYYY-MM-DD format', () {
      final trip = Trip(
        id: 15,
        name: 'Hà Nội Mùa Thu',
        ownerId: 2,
        startDate: DateTime(2026, 10, 5),
        endDate: DateTime(2026, 10, 9),
        budgetLimit: 3000000,
        createdAt: DateTime(2026, 9, 1),
      );

      final json = trip.toJson();
      expect(json['id'], 15);
      expect(json['name'], 'Hà Nội Mùa Thu');
      expect(json['startDate'], '2026-10-05');
      expect(json['endDate'], '2026-10-09');
      expect(json['totalLimit'], 3000000);
      expect(json['createdBy'], 2);
    });

    test('TripMember.fromJson parses member fields with role OWNER', () {
      final json = {
        'groupBudgetId': 5,
        'userId': 99,
        'name': 'Lê Văn C',
        'email': 'levanc@example.com',
        'role': 'OWNER',
        'isOwner': true,
      };

      final member = TripMember.fromJson(json);
      expect(member.userId, 99);
      expect(member.name, 'Lê Văn C');
      expect(member.email, 'levanc@example.com');
      expect(member.isOwner, isTrue);
      expect(member.groupBudgetId, 5);
      expect(member.role, 'OWNER');
    });

    test('TripMember.fromJson derives isOwner true when role is OWNER even if isOwner key is missing', () {
      final json = {
        'userId': 100,
        'name': 'Phạm Văn D',
        'role': 'OWNER',
      };

      final member = TripMember.fromJson(json);
      expect(member.userId, 100);
      expect(member.isOwner, isTrue);
    });

    test('TripMember.fromJson derives isOwner false when role is MEMBER', () {
      final json = {
        'userId': 101,
        'name': 'Hoàng Thị E',
        'role': 'MEMBER',
      };

      final member = TripMember.fromJson(json);
      expect(member.userId, 101);
      expect(member.isOwner, isFalse);
    });
  });

  group('ApiTripRepo HTTP Integration & Contract Tests', () {
    test('getTrips calls GET /api/trips and aggregates budget and members', () async {
      final requests = <http.Request>[];
      final mockHttp = MockHttpClient((req) async {
        requests.add(req);
        final path = req.url.path;

        if (path == '/api/trips') {
          return http.Response(
            jsonEncode([
              {
                'id': 1,
                'name': 'Đà Lạt',
                'createdBy': 10,
                'startDate': '2026-12-20',
                'endDate': '2026-12-25',
                'groupBudgetId': 1,
              },
            ]),
            200,
            headers: {'content-type': 'application/json'},
          );
        } else if (path == '/api/trips/1/budget') {
          return http.Response(
            jsonEncode({
              'id': 1,
              'totalLimit': 5000000,
              'createdBy': 10,
            }),
            200,
            headers: {'content-type': 'application/json'},
          );
        } else if (path == '/api/trips/1/members') {
          return http.Response(
            jsonEncode([
              {
                'groupBudgetId': 1,
                'userId': 10,
                'name': 'Nguyễn Văn A',
                'role': 'OWNER',
                'isOwner': true,
              },
            ]),
            200,
            headers: {'content-type': 'application/json'},
          );
        }
        return http.Response('Not Found', 404);
      });

      final apiClient = ApiClient(client: mockHttp);
      apiClient.setAuthToken('mock_jwt_token');
      final repo = ApiTripRepo(client: apiClient);

      final trips = await repo.getTrips(10);

      expect(trips.length, 1);
      final trip = trips.first;
      expect(trip.id, 1);
      expect(trip.name, 'Đà Lạt');
      expect(trip.budgetLimit, 5000000);
      expect(trip.members.length, 1);
      expect(trip.members.first.userId, 10);
      expect(trip.members.first.isOwner, isTrue);

      // Verify Authorization header was sent
      expect(requests.any((r) => r.headers['authorization'] == 'Bearer mock_jwt_token'), isTrue);
    });

    test('getTripById returns Trip on 200 and null on 404', () async {
      final mockHttp = MockHttpClient((req) async {
        if (req.url.path == '/api/trips/42') {
          return http.Response(
            jsonEncode({
              'id': 42,
              'name': 'Hội An',
              'createdBy': 1,
              'startDate': '2026-11-01',
              'endDate': '2026-11-04',
              'groupBudgetId': 42,
            }),
            200,
            headers: {'content-type': 'application/json'},
          );
        } else if (req.url.path == '/api/trips/42/budget') {
          return http.Response(
            jsonEncode({'id': 42, 'totalLimit': 2500000, 'createdBy': 1}),
            200,
            headers: {'content-type': 'application/json'},
          );
        } else if (req.url.path == '/api/trips/42/members') {
          return http.Response(
            jsonEncode([]),
            200,
            headers: {'content-type': 'application/json'},
          );
        } else if (req.url.path == '/api/trips/999') {
          return http.Response('{"error":"Trip not found"}', 404);
        }
        return http.Response('Not Found', 404);
      });

      final repo = ApiTripRepo(client: ApiClient(client: mockHttp));

      final trip = await repo.getTripById(42);
      expect(trip, isNotNull);
      expect(trip!.id, 42);
      expect(trip.name, 'Hội An');
      expect(trip.budgetLimit, 2500000);

      final notFound = await repo.getTripById(999);
      expect(notFound, isNull);
    });

    test('getTrips propagates error when budget request returns 403 or 500', () async {
      final mockHttp = MockHttpClient((req) async {
        if (req.url.path == '/api/trips') {
          return http.Response(
            jsonEncode([
              {
                'id': 1,
                'name': 'Đà Lạt',
                'createdBy': 10,
                'startDate': '2026-12-20',
                'endDate': '2026-12-25',
              },
            ]),
            200,
            headers: {'content-type': 'application/json'},
          );
        } else if (req.url.path == '/api/trips/1/budget') {
          return http.Response('Forbidden', 403);
        } else if (req.url.path == '/api/trips/1/members') {
          return http.Response(jsonEncode([]), 200, headers: {'content-type': 'application/json'});
        }
        return http.Response('Not Found', 404);
      });

      final repo = ApiTripRepo(client: ApiClient(client: mockHttp));
      expect(() => repo.getTrips(10), throwsA(isA<Exception>()));
    });

    test('getTrips propagates error when members request returns 500', () async {
      final mockHttp = MockHttpClient((req) async {
        if (req.url.path == '/api/trips') {
          return http.Response(
            jsonEncode([
              {
                'id': 1,
                'name': 'Đà Lạt',
                'createdBy': 10,
                'startDate': '2026-12-20',
                'endDate': '2026-12-25',
              },
            ]),
            200,
            headers: {'content-type': 'application/json'},
          );
        } else if (req.url.path == '/api/trips/1/budget') {
          return http.Response(jsonEncode({'id': 1, 'totalLimit': null}), 200, headers: {'content-type': 'application/json'});
        } else if (req.url.path == '/api/trips/1/members') {
          return http.Response('Internal Server Error', 500);
        }
        return http.Response('Not Found', 404);
      });

      final repo = ApiTripRepo(client: ApiClient(client: mockHttp));
      expect(() => repo.getTrips(10), throwsA(isA<Exception>()));
    });

    test('getTripById propagates error when budget or members request fails with 500', () async {
      final mockHttp = MockHttpClient((req) async {
        if (req.url.path == '/api/trips/42') {
          return http.Response(
            jsonEncode({
              'id': 42,
              'name': 'Hội An',
              'createdBy': 1,
              'startDate': '2026-11-01',
              'endDate': '2026-11-04',
            }),
            200,
            headers: {'content-type': 'application/json'},
          );
        } else if (req.url.path == '/api/trips/42/budget') {
          return http.Response('Server Error', 500);
        }
        return http.Response('Not Found', 404);
      });

      final repo = ApiTripRepo(client: ApiClient(client: mockHttp));
      expect(() => repo.getTripById(42), throwsA(isA<Exception>()));
    });

    test('addTrip sends POST /api/trips with strict payload and returns parsed Trip', () async {
      http.Request? capturedPost;

      final mockHttp = MockHttpClient((req) async {
        if (req.method == 'POST' && req.url.path == '/api/trips') {
          capturedPost = req;
          return http.Response(
            jsonEncode({
              'id': 50,
              'name': 'Phú Quốc Resort',
              'createdBy': 7,
              'startDate': '2026-12-01',
              'endDate': '2026-12-05',
              'groupBudgetId': 50,
            }),
            201,
            headers: {'content-type': 'application/json'},
          );
        } else if (req.url.path == '/api/trips/50/members') {
          return http.Response(
            jsonEncode([
              {'groupBudgetId': 50, 'userId': 7, 'name': 'Leader', 'role': 'OWNER', 'isOwner': true},
            ]),
            200,
            headers: {'content-type': 'application/json'},
          );
        }
        return http.Response('Not Found', 404);
      });

      final repo = ApiTripRepo(client: ApiClient(client: mockHttp));

      final created = await repo.addTrip(Trip(
        name: 'Phú Quốc Resort',
        ownerId: 7,
        startDate: DateTime(2026, 12, 1),
        endDate: DateTime(2026, 12, 5),
        budgetLimit: 10000000,
        createdAt: DateTime.now(),
      ));

      expect(created.id, 50);
      expect(created.name, 'Phú Quốc Resort');
      expect(created.budgetLimit, 10000000);

      expect(capturedPost, isNotNull);
      final sentBody = jsonDecode(capturedPost!.body) as Map<String, dynamic>;
      expect(sentBody['name'], 'Phú Quốc Resort');
      expect(sentBody['startDate'], '2026-12-01');
      expect(sentBody['endDate'], '2026-12-05');
      expect(sentBody['totalLimit'], 10000000);
    });

    test('updateTrip sends PUT /api/trips/{id} and budget update', () async {
      final requests = <http.Request>[];

      final mockHttp = MockHttpClient((req) async {
        requests.add(req);
        if (req.method == 'PUT' && req.url.path == '/api/trips/10') {
          return http.Response(
            jsonEncode({
              'id': 10,
              'name': 'Updated Trip Name',
              'createdBy': 1,
              'startDate': '2026-11-01',
              'endDate': '2026-11-05',
              'groupBudgetId': 10,
            }),
            200,
            headers: {'content-type': 'application/json'},
          );
        } else if (req.method == 'PUT' && req.url.path == '/api/trips/10/budget') {
          return http.Response(
            jsonEncode({'id': 10, 'totalLimit': 8000000, 'createdBy': 1}),
            200,
            headers: {'content-type': 'application/json'},
          );
        }
        return http.Response('Not Found', 404);
      });

      final repo = ApiTripRepo(client: ApiClient(client: mockHttp));

      final updated = await repo.updateTrip(Trip(
        id: 10,
        name: 'Updated Trip Name',
        ownerId: 1,
        startDate: DateTime(2026, 11, 1),
        endDate: DateTime(2026, 11, 5),
        budgetLimit: 8000000,
        createdAt: DateTime.now(),
      ));

      expect(updated.name, 'Updated Trip Name');
      expect(requests.any((r) => r.method == 'PUT' && r.url.path == '/api/trips/10'), isTrue);
      expect(requests.any((r) => r.method == 'PUT' && r.url.path == '/api/trips/10/budget'), isTrue);
    });

    test('updateTrip partial failure does not report false success and surfaces persisted state', () async {
      final mockHttp = MockHttpClient((req) async {
        if (req.method == 'PUT' && req.url.path == '/api/trips/10') {
          return http.Response(
            jsonEncode({
              'id': 10,
              'name': 'Updated Trip Name',
              'createdBy': 1,
              'startDate': '2026-11-01',
              'endDate': '2026-11-05',
              'groupBudgetId': 10,
            }),
            200,
            headers: {'content-type': 'application/json'},
          );
        } else if (req.method == 'PUT' && req.url.path == '/api/trips/10/budget') {
          // Budget update fails (e.g. 403 forbidden because acting user is member not owner)
          return http.Response(
            jsonEncode({'error': 'Only owner can update budget limit'}),
            403,
            headers: {'content-type': 'application/json'},
          );
        } else if (req.method == 'GET' && req.url.path == '/api/trips/10/budget') {
          // Persisted budget remains 5,000,000
          return http.Response(
            jsonEncode({'id': 10, 'totalLimit': 5000000, 'createdBy': 1}),
            200,
            headers: {'content-type': 'application/json'},
          );
        }
        return http.Response('Not Found', 404);
      });

      final repo = ApiTripRepo(client: ApiClient(client: mockHttp));

      expect(
        () => repo.updateTrip(Trip(
          id: 10,
          name: 'Updated Trip Name',
          ownerId: 1,
          startDate: DateTime(2026, 11, 1),
          endDate: DateTime(2026, 11, 5),
          budgetLimit: 8000000,
          createdAt: DateTime.now(),
        )),
        throwsA(predicate((e) =>
            e is Exception &&
            e.toString().contains('cập nhật ngân sách thất bại') &&
            e.toString().contains('5000000'))),
      );
    });

    test('updateTrip supports switching to tracking-only mode by sending totalLimit null', () async {
      final requests = <http.Request>[];
      final mockHttp = MockHttpClient((req) async {
        requests.add(req);
        if (req.method == 'PUT' && req.url.path == '/api/trips/10') {
          return http.Response(
            jsonEncode({
              'id': 10,
              'name': 'Tracking Trip',
              'createdBy': 1,
              'startDate': '2026-11-01',
              'endDate': '2026-11-05',
              'groupBudgetId': 10,
            }),
            200,
            headers: {'content-type': 'application/json'},
          );
        } else if (req.method == 'PUT' && req.url.path == '/api/trips/10/budget') {
          return http.Response(
            jsonEncode({'id': 10, 'totalLimit': null, 'createdBy': 1}),
            200,
            headers: {'content-type': 'application/json'},
          );
        }
        return http.Response('Not Found', 404);
      });

      final repo = ApiTripRepo(client: ApiClient(client: mockHttp));
      final updated = await repo.updateTrip(Trip(
        id: 10,
        name: 'Tracking Trip',
        ownerId: 1,
        startDate: DateTime(2026, 11, 1),
        endDate: DateTime(2026, 11, 5),
        budgetLimit: null, // Switching to tracking-only
        createdAt: DateTime.now(),
      ));

      expect(updated.budgetLimit, isNull);
      final budgetReq = requests.firstWhere((r) => r.method == 'PUT' && r.url.path == '/api/trips/10/budget');
      final body = jsonDecode(budgetReq.body) as Map<String, dynamic>;
      expect(body['totalLimit'], isNull);
    });

    test('addTrip and updateTrip validate endDate before sending HTTP requests', () async {
      final repo = ApiTripRepo(client: ApiClient());

      // addTrip missing endDate
      expect(
        () => repo.addTrip(Trip(
          name: 'Invalid Trip',
          ownerId: 1,
          startDate: DateTime(2026, 11, 1),
          endDate: null,
          createdAt: DateTime.now(),
        )),
        throwsArgumentError,
      );

      // addTrip endDate before startDate
      expect(
        () => repo.addTrip(Trip(
          name: 'Invalid Trip',
          ownerId: 1,
          startDate: DateTime(2026, 11, 5),
          endDate: DateTime(2026, 11, 1),
          createdAt: DateTime.now(),
        )),
        throwsArgumentError,
      );

      // updateTrip missing endDate
      expect(
        () => repo.updateTrip(Trip(
          id: 1,
          name: 'Invalid Trip',
          ownerId: 1,
          startDate: DateTime(2026, 11, 1),
          endDate: null,
          createdAt: DateTime.now(),
        )),
        throwsArgumentError,
      );

      // updateTrip endDate before startDate
      expect(
        () => repo.updateTrip(Trip(
          id: 1,
          name: 'Invalid Trip',
          ownerId: 1,
          startDate: DateTime(2026, 11, 5),
          endDate: DateTime(2026, 11, 1),
          createdAt: DateTime.now(),
        )),
        throwsArgumentError,
      );
    });

    test('TripController.addTrip and updateTrip reject null or invalid endDate', () async {
      final ctrl = TripController(FakeTripRepo());

      final res1 = await ctrl.addTrip(
        ownerId: 1,
        name: 'Invalid Trip',
        startDate: DateTime(2026, 11, 1),
        endDate: null,
      );
      expect(res1, isFalse);
      expect(ctrl.errorMessage, contains('Ngày kết thúc không được để trống'));

      final res2 = await ctrl.addTrip(
        ownerId: 1,
        name: 'Invalid Trip',
        startDate: DateTime(2026, 11, 5),
        endDate: DateTime(2026, 11, 1),
      );
      expect(res2, isFalse);
      expect(ctrl.errorMessage, contains('không thể trước ngày bắt đầu'));
    });

    test('group category limits GET, PUT, and DELETE work accurately', () async {
      final requests = <http.Request>[];

      final mockHttp = MockHttpClient((req) async {
        requests.add(req);
        if (req.method == 'GET' && req.url.path == '/api/trips/12/budget/categories') {
          return http.Response(
            jsonEncode([
              {'groupBudgetId': 12, 'categoryId': 1, 'limit': 1500000},
              {'groupBudgetId': 12, 'categoryId': 2, 'limit': 800000},
            ]),
            200,
            headers: {'content-type': 'application/json'},
          );
        } else if (req.method == 'PUT' && req.url.path == '/api/trips/12/budget/categories/3') {
          return http.Response(
            jsonEncode({'groupBudgetId': 12, 'categoryId': 3, 'limit': 600000}),
            200,
            headers: {'content-type': 'application/json'},
          );
        } else if (req.method == 'DELETE' && req.url.path == '/api/trips/12/budget/categories/3') {
          return http.Response('', 204);
        }
        return http.Response('Not Found', 404);
      });

      final repo = ApiTripRepo(client: ApiClient(client: mockHttp));

      final limits = await repo.getGroupCategoryLimits(12);
      expect(limits.length, 2);
      expect(limits.first.categoryId, 1);
      expect(limits.first.limit, 1500000);

      await repo.setGroupCategoryLimit(12, 3, 600000);
      await repo.deleteGroupCategoryLimit(12, 3);

      expect(requests.any((r) => r.method == 'GET' && r.url.path == '/api/trips/12/budget/categories'), isTrue);
      expect(requests.any((r) => r.method == 'PUT' && r.url.path == '/api/trips/12/budget/categories/3'), isTrue);
      expect(requests.any((r) => r.method == 'DELETE' && r.url.path == '/api/trips/12/budget/categories/3'), isTrue);
    });

    test('deleteTrip sends DELETE /api/trips/{id}', () async {
      http.Request? capturedDelete;

      final mockHttp = MockHttpClient((req) async {
        if (req.method == 'DELETE' && req.url.path == '/api/trips/15') {
          capturedDelete = req;
          return http.Response('', 204);
        }
        return http.Response('Not Found', 404);
      });

      final repo = ApiTripRepo(client: ApiClient(client: mockHttp));
      await repo.deleteTrip(15);

      expect(capturedDelete, isNotNull);
      expect(capturedDelete!.method, 'DELETE');
      expect(capturedDelete!.url.path, '/api/trips/15');
    });

    test('member, budget and transaction endpoints send correct requests', () async {
      final requests = <http.Request>[];

      final mockHttp = MockHttpClient((req) async {
        requests.add(req);
        if (req.method == 'POST' && req.url.path == '/api/trips/7/members') {
          return http.Response(
            jsonEncode({'groupBudgetId': 7, 'userId': 88, 'name': 'New Member', 'role': 'MEMBER', 'isOwner': false}),
            201,
            headers: {'content-type': 'application/json'},
          );
        }
        if (req.method == 'DELETE' && req.url.path == '/api/trips/7/members/88') {
          return http.Response('', 204);
        }
        if (req.method == 'PUT' && req.url.path == '/api/trips/7/budget') {
          return http.Response(jsonEncode({'id': 7, 'totalLimit': 4000000}), 200);
        }
        if (req.method == 'POST' && req.url.path == '/api/trips/7/transactions/99') {
          return http.Response(jsonEncode({'id': 99, 'tripId': 7}), 200);
        }
        if (req.method == 'DELETE' && req.url.path == '/api/trips/7/transactions/99') {
          return http.Response('', 204);
        }
        if (req.method == 'POST' && req.url.path == '/api/trips/7/leave') {
          return http.Response('', 204);
        }
        return http.Response('Not Found', 404);
      });

      final repo = ApiTripRepo(client: ApiClient(client: mockHttp));

      await repo.addMember(7, const TripMember(userId: 88, name: 'New Member'));
      await repo.removeMember(7, 88);
      await repo.updateBudgetLimit(7, 4000000);
      await repo.attachTransaction(7, 99);
      await repo.detachTransaction(7, 99);
      await repo.leaveTrip(7);

      expect(requests.any((r) => r.method == 'POST' && r.url.path == '/api/trips/7/members'), isTrue);
      expect(requests.any((r) => r.method == 'DELETE' && r.url.path == '/api/trips/7/members/88'), isTrue);
      expect(requests.any((r) => r.method == 'PUT' && r.url.path == '/api/trips/7/budget'), isTrue);
      expect(requests.any((r) => r.method == 'POST' && r.url.path == '/api/trips/7/transactions/99'), isTrue);
      expect(requests.any((r) => r.method == 'DELETE' && r.url.path == '/api/trips/7/transactions/99'), isTrue);
      expect(requests.any((r) => r.method == 'POST' && r.url.path == '/api/trips/7/leave'), isTrue);
    });

    test('ApiTripRepo rethrows on server error (no silent mock fallback)', () async {
      final mockHttp = MockHttpClient((req) async {
        return http.Response('{"error":"Internal Server Error"}', 500);
      });

      final repo = ApiTripRepo(client: ApiClient(client: mockHttp));

      expect(() => repo.getTrips(1), throwsA(isA<Exception>()));
    });
  });

  group('TripController Lifecycle, State & Concurrency Tests', () {
    test('initial state is uninitialized', () {
      final fakeRepo = FakeTripRepo();
      final controller = TripController(fakeRepo);

      expect(controller.trips, isEmpty);
      expect(controller.isLoading, isFalse);
      expect(controller.isLoaded, isFalse);
      expect(controller.currentUserId, isNull);
      expect(controller.errorMessage, isNull);
    });

    test('load populates trips and marks controller loaded', () async {
      final fakeRepo = FakeTripRepo()
        ..currentResult = [
          Trip(
            id: 1,
            name: 'Đà Nẵng',
            ownerId: 5,
            startDate: DateTime(2026, 12, 1),
            createdAt: DateTime.now(),
          ),
        ];

      final controller = TripController(fakeRepo);
      await controller.load(5);

      expect(controller.trips.length, 1);
      expect(controller.trips.first.name, 'Đà Nẵng');
      expect(controller.isLoaded, isTrue);
      expect(controller.currentUserId, 5);
      expect(controller.isLoading, isFalse);
    });

    test('account switch immediately wipes previous user trips', () async {
      final fakeRepo = FakeTripRepo()
        ..currentResult = [
          Trip(id: 1, name: 'User 1 Trip', ownerId: 1, startDate: DateTime.now(), createdAt: DateTime.now()),
        ];

      final controller = TripController(fakeRepo);
      await controller.load(1);
      expect(controller.trips.length, 1);

      // Now switch to user 2 with delayed response
      fakeRepo.delayMs = 100;
      fakeRepo.currentResult = [
        Trip(id: 2, name: 'User 2 Trip', ownerId: 2, startDate: DateTime.now(), createdAt: DateTime.now()),
      ];

      final switchFuture = controller.load(2);

      // State must be immediately wiped during fetch of user 2
      expect(controller.trips, isEmpty);
      expect(controller.isLoaded, isFalse);
      expect(controller.currentUserId, 2);

      await switchFuture;
      expect(controller.trips.length, 1);
      expect(controller.trips.first.name, 'User 2 Trip');
      expect(controller.isLoaded, isTrue);
    });

    test('race condition: stale response from outdated request is discarded', () async {
      final fakeRepo = FakeTripRepo();
      final controller = TripController(fakeRepo);

      // Request 1: slow response for User 1
      fakeRepo.delayMs = 150;
      fakeRepo.currentResult = [
        Trip(id: 1, name: 'Stale Trip User 1', ownerId: 1, startDate: DateTime.now(), createdAt: DateTime.now()),
      ];
      final req1 = controller.load(1);

      // Rapidly trigger request 2 for User 2 with no delay
      fakeRepo.delayMs = 0;
      fakeRepo.currentResult = [
        Trip(id: 2, name: 'Fresh Trip User 2', ownerId: 2, startDate: DateTime.now(), createdAt: DateTime.now()),
      ];
      await controller.load(2);

      // Await slow request 1
      await req1;

      // Stale response must be discarded; User 2 trip remains active
      expect(controller.currentUserId, 2);
      expect(controller.trips.length, 1);
      expect(controller.trips.first.name, 'Fresh Trip User 2');
    });

    test('clear wipes trips, user ID, and loaded state on logout', () async {
      final fakeRepo = FakeTripRepo()
        ..currentResult = [
          Trip(id: 1, name: 'Trip', ownerId: 10, startDate: DateTime.now(), createdAt: DateTime.now()),
        ];

      final controller = TripController(fakeRepo);
      await controller.load(10);
      expect(controller.isLoaded, isTrue);

      controller.clear();

      expect(controller.trips, isEmpty);
      expect(controller.currentUserId, isNull);
      expect(controller.isLoaded, isFalse);
      expect(controller.isLoading, isFalse);
    });
  });

  group('API-only repository wiring in BudgetBuddyApp', () {
    testWidgets('every repository not injected by the test is the real API implementation', (tester) async {
      final client = ApiClient(
        client: MockHttpClient((req) async => http.Response('[]', 200)),
      );
      // Only the auth repository is a test fake (no network sign-in needed).
      await tester.pumpWidget(BudgetBuddyApp(
        authRepo: MockAuthRepo(),
        apiClient: client,
      ));
      await tester.pump();

      final context = tester.element(find.byType(MaterialApp));
      expect(Provider.of<TripRepo>(context, listen: false), isA<ApiTripRepo>());
      expect(Provider.of<TemplateRepo>(context, listen: false), isA<ApiTemplateRepo>());
      expect(Provider.of<WalletRepo>(context, listen: false), isA<ApiWalletRepo>());
      expect(Provider.of<NotificationRepo>(context, listen: false), isA<ApiNotificationRepo>());
      expect(Provider.of<CategoryRepo>(context, listen: false), isA<ApiCategoryRepo>());
      expect(Provider.of<BudgetRepo>(context, listen: false), isA<ApiBudgetRepo>());
      expect(Provider.of<TransactionRepo>(context, listen: false), isA<ApiTransactionRepo>());
    });

    testWidgets('ApiMode with ApiClient activates ApiTripRepo', (tester) async {
      final mockHttp = MockHttpClient((req) async => http.Response('[]', 200));
      final client = ApiClient(client: mockHttp);

      await tester.pumpWidget(BudgetBuddyApp(
        apiClient: client,
      ));
      await tester.pump();

      final context = tester.element(find.byType(MaterialApp));
      final tripRepo = Provider.of<TripRepo>(context, listen: false);

      expect(tripRepo, isA<ApiTripRepo>());
    });
  });
}
