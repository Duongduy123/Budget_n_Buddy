import 'dart:convert';

import 'package:budget_buddy/core/services/api_client.dart';
import 'package:budget_buddy/core/utils/api_fields.dart';
import 'package:budget_buddy/data/repos/api_group_budget_repo.dart';
import 'package:budget_buddy/data/repos/api_transaction_repo.dart';
import 'package:budget_buddy/domain/entities/expense_allocation.dart';
import 'package:budget_buddy/domain/entities/group_budget.dart';
import 'package:budget_buddy/domain/entities/transaction.dart';
import 'package:budget_buddy/domain/entities/trip.dart';
import 'package:budget_buddy/features/groups/presentation/controllers/group_budget_controller.dart';
import 'package:budget_buddy/features/groups/presentation/controllers/group_workspace_controller.dart';
import 'package:budget_buddy/features/groups/presentation/controllers/member_import_controller.dart';
import 'package:budget_buddy/features/groups/presentation/group_errors.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart' as http_testing;

import 'support/fake_group_budget_repo.dart';

class _Net {
  final List<http.Request> requests = [];
  final http.Response Function(http.Request) handler;
  _Net(this.handler);
  late final ApiClient client = ApiClient(
    client: http_testing.MockClient((r) async {
      requests.add(r);
      return handler(r);
    }),
  );
}

http.Response _json(Object? body, [int status = 200]) => http.Response(
  jsonEncode(body),
  status,
  headers: {'content-type': 'application/json; charset=utf-8'},
);

Map<String, dynamic> _group([Map<String, dynamic>? o]) => {
  'id': 5,
  'name': 'Gia đình',
  'tag': 'FAMILY',
  'ownerId': 1,
  'totalLimit': null,
  'eventId': null,
  'kind': 'STANDALONE',
  'actorRole': 'OWNER',
  ...?o,
};

Map<String, dynamic> _txJson([Map<String, dynamic>? o]) => {
  'id': 11,
  'userId': 1,
  'categoryId': 3,
  'amount': 500000,
  'date': '2026-12-01T10:00:00',
  'title': 'Ăn tối',
  'createdAt': '2026-12-01T10:00:00',
  ...?o,
};

Transaction _tx({int? tripId, int? groupBudgetId, ExpenseAllocation? alloc}) =>
    Transaction(
      userId: 1,
      categoryId: 3,
      amount: 500000,
      date: DateTime(2026, 12, 1, 10),
      title: 'Ăn tối',
      tripId: tripId,
      groupBudgetId: groupBudgetId,
      allocation: alloc,
    );

TripMember _m(int id, String name, {String role = 'MEMBER'}) =>
    TripMember(userId: id, name: name, role: role, email: '$name@x.vn');

GroupBudget _g(int id, String name, {int? eventId, String role = 'OWNER'}) =>
    GroupBudget(
      id: id,
      name: name,
      tag: 'FRIENDS',
      ownerId: 1,
      eventId: eventId,
      actorRole: role,
    );

void main() {
  group('GroupBudget entity', () {
    test('standalone: nullable eventId decodes, tracking-only limit is null', () {
      final g = GroupBudget.fromJson(_group());
      expect(g.isStandalone, isTrue);
      expect(g.eventId, isNull);
      expect(g.totalLimit, isNull);
      expect(g.actorIsOwner, isTrue);
      expect(g.groupTag, GroupTag.family);
    });

    test('event-linked: group id and event id are different identities', () {
      final g = GroupBudget.fromJson(
        _group({'id': 12, 'eventId': 7, 'kind': 'EVENT_LINKED', 'totalLimit': 900000}),
      );
      expect(g.id, 12);
      expect(g.eventId, 7);
      expect(g.isEventLinked, isTrue);
      expect(g.totalLimit, 900000);
    });

    test('kind and eventId that disagree are a data error', () {
      expect(
        () => GroupBudget.fromJson(_group({'kind': 'EVENT_LINKED'})),
        throwsA(isA<ApiDataException>()),
      );
      expect(
        () => GroupBudget.fromJson(_group({'eventId': 3})),
        throwsA(isA<ApiDataException>()),
      );
    });

    test('a non-integer or fractional limit is rejected, never truncated', () {
      expect(
        () => GroupBudget.fromJson(_group({'totalLimit': 1500.5})),
        throwsA(isA<ApiDataException>()),
      );
    });

    test('a historical unknown tag is shown as OTHER', () {
      expect(
        GroupBudget.fromJson(_group({'tag': 'LEGACY'})).groupTag,
        GroupTag.other,
      );
    });
  });

  group('transaction scope (group_budget_id is the financial scope)', () {
    test('response carries groupBudgetId; a standalone row has no tripId', () {
      final t = Transaction.fromJson(_txJson({'groupBudgetId': 5}));
      expect(t.groupBudgetId, 5);
      expect(t.tripId, isNull);
      expect(t.isGroupScoped, isTrue);
    });

    test('Event row carries both mirror and canonical scope', () {
      final t = Transaction.fromJson(_txJson({'groupBudgetId': 9, 'tripId': 2}));
      expect(t.groupBudgetId, 9);
      expect(t.tripId, 2);
      expect(t.isGroupScoped, isTrue);
    });

    test('a personal row is not group scoped; a tripId-only legacy row is', () {
      expect(Transaction.fromJson(_txJson()).isGroupScoped, isFalse);
      expect(Transaction.fromJson(_txJson({'tripId': 4})).isGroupScoped, isTrue);
    });

    Future<Map<String, dynamic>> sentBody(Transaction t) async {
      final net = _Net((r) => _json(_txJson({'groupBudgetId': t.groupBudgetId}), 201));
      await ApiTransactionRepo(client: net.client).addTransaction(t);
      final post = net.requests.singleWhere((r) => r.method == 'POST' && r.url.path.endsWith('/transactions'));
      return jsonDecode(post.body) as Map<String, dynamic>;
    }

    test('standalone write sends groupBudgetId and NO trip key at all', () async {
      final body = await sentBody(
        _tx(
          groupBudgetId: 5,
          alloc: const ExpenseAllocation(
            mode: SplitMode.equal,
            participantUserIds: [1, 2],
          ),
        ),
      );
      expect(body['groupBudgetId'], 5);
      expect(body.containsKey('tripId'), isFalse); // never {tripId:null, groupBudgetId:G}
      expect(body['splitMode'], 'EQUAL');
      expect(body['participantUserIds'], [1, 2]);
    });

    test('Event write keeps the Event input only', () async {
      final body = await sentBody(_tx(tripId: 7));
      expect(body['tripId'], 7);
      expect(body.containsKey('groupBudgetId'), isFalse);
    });

    test('personal write sends neither scope field', () async {
      final body = await sentBody(_tx());
      expect(body.containsKey('tripId'), isFalse);
      expect(body.containsKey('groupBudgetId'), isFalse);
    });

    test('editing a standalone expense keeps ONLY the group scope on the wire', () async {
      final net = _Net((r) => _json(_txJson({'groupBudgetId': 5}), 200));
      final edited = _tx(groupBudgetId: 5).copyWith(id: 11, amount: 600000);
      await ApiTransactionRepo(client: net.client).updateTransaction(edited);
      final put = net.requests.singleWhere((r) => r.method == 'PUT');
      final body = jsonDecode(put.body) as Map<String, dynamic>;
      expect(put.url.path, endsWith('/transactions/11'));
      expect(body['groupBudgetId'], 5);
      expect(body.containsKey('tripId'), isFalse);
      expect(body['amount'], 600000);
    });

    test('manual split amounts are validated before any request', () async {
      final net = _Net((r) => _json(_txJson(), 201));
      final repo = ApiTransactionRepo(client: net.client);
      await expectLater(
        repo.addTransaction(
          _tx(
            groupBudgetId: 5,
            alloc: const ExpenseAllocation(
              mode: SplitMode.manual,
              participantUserIds: [1, 2],
              manualAmounts: {1: 100000, 2: 100000}, // != 500000
            ),
          ),
        ),
        throwsA(isA<ArgumentError>()),
      );
      expect(net.requests, isEmpty);
    });
  });

  group('ApiGroupBudgetRepo', () {
    test('list sends the kind and decodes nullable event ids', () async {
      final net = _Net(
        (r) => _json([_group(), _group({'id': 6, 'eventId': 3, 'kind': 'EVENT_LINKED'})]),
      );
      final list = await ApiGroupBudgetRepo(client: net.client).list(kind: 'ALL');
      expect(net.requests.single.url.queryParameters['kind'], 'ALL');
      expect(list.map((g) => g.eventId), [null, 3]);
    });

    test('create sends only name, tag and an optional limit', () async {
      final net = _Net((r) => _json(_group({'id': 8, 'name': 'Nhóm học'}), 201));
      final g = await ApiGroupBudgetRepo(
        client: net.client,
      ).create(name: '  Nhóm học ', tag: 'FRIENDS', totalLimit: 3000000);
      final body = jsonDecode(net.requests.single.body) as Map<String, dynamic>;
      expect(body, {'name': 'Nhóm học', 'tag': 'FRIENDS', 'totalLimit': 3000000});
      expect(g.id, 8);
      // tracking-only: the field is omitted, never 0
      final net2 = _Net((r) => _json(_group(), 201));
      await ApiGroupBudgetRepo(client: net2.client).create(name: 'A', tag: 'OTHER');
      expect(
        (jsonDecode(net2.requests.single.body) as Map).containsKey('totalLimit'),
        isFalse,
      );
    });

    test('a malformed 2xx create answer is an UNKNOWN write outcome', () async {
      final net = _Net((r) => _json({'name': 'x'}, 201));
      await expectLater(
        ApiGroupBudgetRepo(client: net.client).create(name: 'A', tag: 'OTHER'),
        throwsA(
          isA<ApiDataException>().having((e) => e.writeOutcomeUnknown, 'unknown', isTrue),
        ),
      );
    });

    test('tracking-only is sent as an explicit null; invalid limits send nothing', () async {
      final net = _Net((r) => _json(_group()));
      final repo = ApiGroupBudgetRepo(client: net.client);
      await repo.setBudget(5, null);
      final put = net.requests.single;
      expect(put.method, 'PUT');
      expect(put.url.path, endsWith('/group-budgets/5/budget'));
      expect(jsonDecode(put.body), {'totalLimit': null});
      for (final bad in [0, -1, 9007199254740992]) {
        await expectLater(repo.setBudget(5, bad), throwsA(anything));
      }
      expect(net.requests, hasLength(1));
    });

    test('member add uses the server user id; nothing else is copied', () async {
      final net = _Net((r) => _json({'userId': 2}, 201));
      await ApiGroupBudgetRepo(client: net.client).addMemberById(5, 2);
      final req = net.requests.single;
      expect(req.url.path, endsWith('/group-budgets/5/members'));
      expect(jsonDecode(req.body), {'userId': 2});
    });
  });

  group('GroupError', () {
    test('parses status and contract code', () {
      final e = GroupError.of(
        FakeGroupBudgetRepo.api(409, 'GROUP_FINANCE_NOT_ENABLED'),
      );
      expect(e.status, 409);
      expect(e.financeDisabled, isTrue);
      expect(e.describe('x'), contains('chưa được bật'));
      expect(GroupError.of(Exception('timeout')).hasDefinitiveAnswer, isFalse);
    });
  });

  group('MemberImportController', () {
    late FakeGroupBudgetRepo repo;

    setUp(() {
      repo = FakeGroupBudgetRepo(
        groups: [_g(1, 'Bạn thân'), _g(2, 'Lớp 12', role: 'MEMBER'), _g(3, 'Sự kiện cũ', eventId: 7)],
        members: {
          1: [_m(1, 'Tôi', role: 'OWNER'), _m(2, 'An'), _m(3, 'Bình')],
          2: [_m(3, 'Bình'), _m(4, 'Chi'), _m(5, 'Dũng')],
          3: [_m(5, 'Dũng'), _m(6, 'Em')],
        },
      );
    });

    Future<MemberImportController> ready({Set<int> existing = const {}}) async {
      final c = MemberImportController(repo, actorUserId: 1);
      c.setExcluded(existing);
      await c.loadSources();
      return c;
    }

    test('lists accessible groups of every kind via kind=ALL', () async {
      final c = await ready();
      expect(repo.calls, contains('list:ALL'));
      expect(c.sources.map((g) => g.id), [1, 2, 3]);
    });

    test('several source groups: deduplicated by user id, actor and existing members excluded', () async {
      final c = await ready(existing: {4});
      await c.toggleGroup(1, true);
      await c.toggleGroup(2, true);
      final ids = c.candidates.map((x) => x.userId).toList();
      expect(ids, [2, 3, 5]); // 1 actor, 4 already a member, 3 only once
      final binh = c.candidates.firstWhere((x) => x.userId == 3);
      expect(binh.sourceNames, ['Bạn thân', 'Lớp 12']);
    });

    test('members are fetched only for selected groups', () async {
      final c = await ready();
      await c.toggleGroup(2, true);
      expect(repo.calls.where((x) => x.startsWith('members:')), ['members:2']);
    });

    test('select all selects every unique candidate; clearing works', () async {
      final c = await ready();
      await c.toggleGroup(1, true);
      await c.toggleGroup(2, true);
      c.setAll(true);
      expect(c.selectedUserIds, {2, 3, 4, 5});
      expect(c.allSelected, isTrue);
      c.setAll(false);
      expect(c.selectedUserIds, isEmpty);
    });

    test('deselecting a group drops users no other selected group offers', () async {
      final c = await ready();
      await c.toggleGroup(1, true);
      await c.toggleGroup(2, true);
      c.setAll(true);
      await c.toggleGroup(2, false);
      expect(c.selectedUserIds, {2, 3}); // 4, 5 only came from group 2
    });

    test('a source whose members cannot be read is reported, not treated as empty', () async {
      final c = await ready();
      repo.membersError = Exception('API Error [403]: denied');
      await c.toggleGroup(1, true);
      expect(c.memberError(1), isNotNull);
      expect(c.isGroupSelected(1), isFalse);
    });

    test('run sends ONE add per selected user, only identities, to the target', () async {
      final c = await ready();
      await c.toggleGroup(1, true);
      c.setAll(true);
      c.bindTarget(
        loadMembers: () => repo.members(50),
        addMember: (u) => repo.addMemberById(50, u),
      );
      await c.run();
      expect(repo.adds, [(group: 50, user: 2), (group: 50, user: 3)]);
      expect(c.count(ImportStatus.added), 2);
      // the source group is never written to
      expect(repo.calls.where((x) => x.startsWith('add:1:')), isEmpty);
    });

    test('partial success: duplicate, refusal and unknown are reported per member', () async {
      final c = await ready();
      await c.toggleGroup(1, true);
      await c.toggleGroup(2, true);
      c.setAll(true); // 2,3,4,5
      repo.addErrors[2] = FakeGroupBudgetRepo.api(409, 'INVALID_GROUP_INPUT', 'Already a member');
      repo.addErrors[3] = FakeGroupBudgetRepo.api(403, 'GROUP_ACCESS_DENIED');
      repo.addErrors[4] = Exception('Connection timed out'); // no definitive answer
      c.bindTarget(
        loadMembers: () => repo.members(50),
        addMember: (u) => repo.addMemberById(50, u),
      );
      await c.run();
      expect(c.outcomes[2]!.status, ImportStatus.alreadyMember);
      expect(c.outcomes[3]!.status, ImportStatus.rejected);
      expect(c.outcomes[4]!.status, ImportStatus.unknown);
      expect(c.outcomes[5]!.status, ImportStatus.added);
      expect(repo.adds.map((a) => a.user), [5]); // success preserved, others not forced
      expect(c.hasUnresolved, isTrue);
    });

    test('retry re-reads the target first and re-sends ONLY members still absent', () async {
      final c = await ready();
      await c.toggleGroup(2, true);
      c.setAll(true); // 3,4,5
      repo.addErrors[3] = Exception('timeout');
      repo.addErrors[4] = Exception('timeout');
      c.bindTarget(
        loadMembers: () => repo.members(50),
        addMember: (u) => repo.addMemberById(50, u),
      );
      await c.run();
      expect(c.count(ImportStatus.unknown), 2);
      // Member 3 was in fact added (lost response); 4 was not.
      repo.addErrors.remove(3);
      repo.memberLists[50] = [...(repo.memberLists[50] ?? []), _m(3, 'Bình')];
      repo.addErrors.remove(4);
      repo.calls.clear();
      await c.retryUnresolved();
      expect(c.outcomes[3]!.status, ImportStatus.added);
      expect(c.outcomes[4]!.status, ImportStatus.added);
      expect(repo.calls.where((x) => x.startsWith('add:')), ['add:50:4']);
      expect(repo.calls.first, 'members:50'); // re-read before any retry
      expect(c.outcomes[5]!.status, ImportStatus.added); // never sent twice
      expect(repo.adds.where((a) => a.user == 5), hasLength(1));
    });

    test('if the target cannot be re-read nothing is retried', () async {
      final c = await ready();
      await c.toggleGroup(2, true);
      c.toggleUser(3, true);
      repo.addErrors[3] = Exception('timeout');
      var reads = 0;
      c.bindTarget(
        loadMembers: () async {
          reads++;
          throw Exception('offline');
        },
        addMember: (u) => repo.addMemberById(50, u),
      );
      await c.run();
      repo.calls.clear();
      await c.retryUnresolved();
      expect(reads, 1);
      expect(repo.calls, isEmpty);
      expect(c.outcomes[3]!.status, ImportStatus.unknown);
    });

    test('run twice does not resend resolved users', () async {
      final c = await ready();
      await c.toggleGroup(1, true);
      c.setAll(true);
      c.bindTarget(
        loadMembers: () => repo.members(50),
        addMember: (u) => repo.addMemberById(50, u),
      );
      await c.run();
      await c.run();
      expect(repo.adds, hasLength(2));
    });
  });

  group('GroupBudgetController', () {
    test('loads ALL kinds and separates standalone from Event groups', () async {
      final repo = FakeGroupBudgetRepo(groups: [_g(1, 'A'), _g(2, 'B', eventId: 4)]);
      final c = GroupBudgetController(repo);
      await c.load(1);
      expect(c.groups, hasLength(2));
      expect(c.standalone.map((g) => g.id), [1]);
      expect(c.findByEvent(4)!.id, 2);
    });

    test('clear (logout / account switch) wipes groups and cached members', () async {
      final repo = FakeGroupBudgetRepo(
        groups: [_g(1, 'A')],
        members: {1: [_m(1, 'Tôi')]},
      );
      final c = GroupBudgetController(repo);
      await c.load(1);
      await c.loadMembers(1);
      expect(c.membersOf(1), isNotNull);
      c.clear();
      expect(c.groups, isEmpty);
      expect(c.membersOf(1), isNull);
      expect(c.currentUserId, isNull);
    });

    test('a stale list response for the previous account is discarded', () async {
      final repo = FakeGroupBudgetRepo(groups: [_g(1, 'Của A')])
        ..listDelay = const Duration(milliseconds: 30);
      final c = GroupBudgetController(repo);
      final first = c.load(1);
      repo.groups = [_g(2, 'Của B')];
      final second = c.load(2);
      await Future.wait([first, second]);
      expect(c.groups.map((g) => g.name), ['Của B']);
    });

    test('create: success appends the SERVER group; unknown outcome blocks a new create', () async {
      final repo = FakeGroupBudgetRepo();
      final c = GroupBudgetController(repo);
      await c.load(1);
      expect(await c.create(name: 'Mới', tag: 'FRIENDS'), isTrue);
      expect(c.lastCreated!.id, 900);

      repo.createError = Exception('Connection reset'); // no definitive answer
      expect(await c.create(name: 'Hai', tag: 'FRIENDS'), isFalse);
      expect(c.createOutcomeUnknown, isTrue);
      repo.createError = null;
      final before = repo.calls.length;
      expect(await c.create(name: 'Hai', tag: 'FRIENDS'), isFalse); // blocked
      expect(repo.calls.length, before);
      c.acknowledgeUnknownCreate();
      expect(await c.create(name: 'Hai', tag: 'FRIENDS'), isTrue);
    });

    test('archive with outstanding debt is refused with the server reason and keeps the group', () async {
      final repo = FakeGroupBudgetRepo(groups: [_g(1, 'A')])
        ..archiveError = FakeGroupBudgetRepo.api(409, 'GROUP_HAS_OUTSTANDING_DEBT');
      final c = GroupBudgetController(repo);
      await c.load(1);
      expect(await c.archive(1), isFalse);
      expect(c.errorMessage, contains('nợ'));
      expect(c.findById(1), isNotNull);
    });

    test('leave / archive success removes the group from the active list', () async {
      final repo = FakeGroupBudgetRepo(groups: [_g(1, 'A'), _g(2, 'B')]);
      final c = GroupBudgetController(repo);
      await c.load(1);
      expect(await c.leave(1), isTrue);
      expect(await c.archive(2), isTrue);
      expect(c.groups, isEmpty);
    });

    test('financeDisabled is surfaced from a 409 GROUP_FINANCE_NOT_ENABLED write', () async {
      final repo = FakeGroupBudgetRepo(groups: [_g(1, 'A')]);
      final c = GroupBudgetController(repo);
      await c.load(1);
      repo.createError = FakeGroupBudgetRepo.api(409, 'GROUP_FINANCE_NOT_ENABLED');
      await c.create(name: 'X', tag: 'OTHER');
      expect(c.financeDisabled, isTrue);
    });
  });

  group('GroupWorkspaceController', () {
    test('loads ledger, summary and member summaries independently', () async {
      final repo = FakeGroupBudgetRepo(
        txs: [Transaction.fromJson(_txJson({'groupBudgetId': 5}))],
      )..summaryError = Exception('boom');
      final w = GroupWorkspaceController(repo, 5);
      await w.load();
      expect(w.status, GroupWorkspaceStatus.ready);
      expect(w.transactions, hasLength(1));
      expect(w.summary, isNull); // unavailable, never zero
      expect(w.summaryFailed, isTrue);
    });

    test('capability OFF is reported as finance-disabled, not as an empty ledger', () async {
      final repo = FakeGroupBudgetRepo()
        ..txError = FakeGroupBudgetRepo.api(409, 'GROUP_FINANCE_NOT_ENABLED');
      final w = GroupWorkspaceController(repo, 5);
      await w.load();
      expect(w.hasError, isTrue);
      expect(w.financeDisabled, isTrue);
      expect(w.transactions, isNull);
    });

    test('only the newest load applies (stale response dropped)', () async {
      final repo = FakeGroupBudgetRepo(
        txs: [Transaction.fromJson(_txJson({'groupBudgetId': 5}))],
      );
      final w = GroupWorkspaceController(repo, 5);
      final a = w.load();
      repo.txs = [
        Transaction.fromJson(_txJson({'id': 1, 'groupBudgetId': 5})),
        Transaction.fromJson(_txJson({'id': 2, 'groupBudgetId': 5})),
      ];
      final b = w.load();
      await Future.wait([a, b]);
      expect(w.transactions, hasLength(2));
    });
  });
}
