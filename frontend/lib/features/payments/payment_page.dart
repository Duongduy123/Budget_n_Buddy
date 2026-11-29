import '../../core/utils/vnd_amount.dart';

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:uuid/uuid.dart';

import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';

import '../../core/constants/api_constants.dart';
import '../../core/services/api_client.dart';
import '../auth/presentation/controllers/auth_controller.dart';

/// Server-authorized payments: reviewed requests retain their key for safe retry.
class PaymentPage extends StatefulWidget {
  final int? eventId;
  final int? ownerId;
  const PaymentPage({super.key, this.eventId, this.ownerId});
  @override
  State<PaymentPage> createState() => _PaymentPageState();
}

class _PaymentPageState extends State<PaymentPage> {
  final email = TextEditingController();
  final amount = TextEditingController();
  List<Map<String, dynamic>> wallets = [], debts = [], proposals = [];
  List<Map<String, dynamic>> receipts = [];
  int? source, actor;
  bool busy = false;
  bool awaitingOutcome = false;
  String? error, message;
  String? confirmation;
  Map<String, dynamic>? reviewed;
  String? reviewedUrl;
  String? restoredJournalKey;
  String pendingKey(int identity) =>
      'pending-member-payment-$identity-${widget.eventId ?? 'direct'}';
  String url(String path) => '${ApiConstants.baseUrl}$path';
  void invalidatePreview() {
    if (reviewed != null && !awaitingOutcome && !busy) {
      setState(() {
        reviewed = null;
        message = null;
      });
    }
  }

  @override
  void initState() {
    super.initState();
    email.addListener(invalidatePreview);
    amount.addListener(invalidatePreview);
  }

  ApiClient get client => context.read<ApiClient>();
  List<Map<String, dynamic>> rows(dynamic value) =>
      (value as List).map((e) => Map<String, dynamic>.from(e as Map)).toList();

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final next = context.watch<AuthController>().user?.id;
    if (actor != next) {
      actor = next;
      reviewed = null;
      awaitingOutcome = false;
      wallets = [];
      debts = [];
      proposals = [];
      receipts = [];
      source = null;
      message = null;
      error = null;
      confirmation = null;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) load();
      });
    }
  }

  Future<void> perform(Future<void> Function(int) operation) async {
    if (busy || actor == null) return;
    final identity = actor!;
    setState(() {
      busy = true;
      error = null;
    });
    try {
      await operation(identity);
    } catch (e) {
      if (mounted && actor == identity) {
        setState(() {
          error =
              'Thao tác chưa hoàn tất: $e. Nếu đã gửi, hãy thử lại cùng yêu cầu để kiểm tra biên nhận.';
        });
        ScaffoldMessenger.maybeOf(context)
            ?.showSnackBar(SnackBar(content: Text(error!)));
      }
    } finally {
      if (mounted) {
        setState(() {
          busy = false;
        });
      }
    }
  }

  Future<void> load() => perform(refreshData);

  Future<void> refreshData(int identity) async {
    final w = rows(await client.get(url('/wallets')));
    final history = rows(await client.get(url('/wallet-transfers')));
    final storage = await SharedPreferences.getInstance();
    final prefix = pendingKey(identity);
    final keys =
        storage
            .getKeys()
            .where((k) => k == prefix || k.startsWith('$prefix-'))
            .toList()
          ..sort();
    final journalKey = keys.isEmpty ? null : keys.first;
    final saved = journalKey == null ? null : storage.getString(journalKey);
    final d = widget.eventId == null
        ? rows(await client.get(url('/debts/mine')))
        : rows(await client.get(url('/events/${widget.eventId}/debts')));
    final p = widget.eventId == null
        ? <Map<String, dynamic>>[]
        : rows(
            await client.get(
              url('/events/${widget.eventId}/debt-offset-proposals'),
            ),
          );
    if (!mounted || actor != identity) return;
    setState(() {
      wallets = w;
      debts = d;
      proposals = p;
      receipts = history;
      if (saved != null && reviewed == null) {
        final pending = jsonDecode(saved) as Map;
        reviewed = Map<String, dynamic>.from(pending['body'] as Map);
        reviewedUrl = pending['url'] as String;
        restoredJournalKey = journalKey;
        awaitingOutcome = true;
        message =
            '${pending['label'] ?? reviewed.toString()} · Chưa xác định kết quả; thử lại giữ nguyên yêu cầu.';
        confirmation = message;
      }
      if (!w.any((e) => e['id'] == source)) {
        source = w.isEmpty ? null : w.first['id'] as int;
      }
    });
  }

  Future<void> reviewPayment([Map<String, dynamic>? debt]) => perform((
    identity,
  ) async {
    if (awaitingOutcome) {
      throw StateError('Hãy xác định kết quả yêu cầu đang chờ trước');
    }
    final money = tryParseVnd(amount.text.trim());
    if (money == null || money <= 0 || source == null) {
      throw StateError('Chọn ví và nhập số tiền VND nguyên dương');
    }
    final destination = Map<String, dynamic>.from(
      await client.get(
        debt == null
            ? url(
                '/wallet-transfers/recipient?email=${Uri.encodeQueryComponent(email.text.trim())}',
              )
            : url('/debts/${debt['id']}/receiving-wallet'),
      ) as Map,
    );
    if (!mounted || actor != identity) return;
    setState(() {
      reviewedUrl = debt == null
          ? '/wallet-transfers'
          : '/debts/${debt['id']}/payments';
      reviewed = {
        'recipientUserId': destination['userId'],
        'fromWalletId': source,
        'toWalletId': destination['walletId'],
        'amount': money,
        'idempotencyKey': const Uuid().v4(),
        'expectedRoutingVersion': destination['routingVersion'],
        if (debt != null) 'expectedDebtVersion': debt['version'],
      };
      message =
          'Từ ví ${wallets.firstWhere((w) => w['id'] == source)['name']}: gửi $money₫ đến ${destination['name']} · ví ${destination['walletName']}. '
          '${debt == null ? 'Chuyển tự do không trả khoản nợ.' : 'Khoản nợ #${debt['id']}; lượt ${debt['paymentCount'] + 1}/3.'}';
      confirmation = message;
    });
  });

  Future<void> refreshAfterWrite(int identity) async {
    try {
      await refreshData(identity);
    } catch (_) {
      if (!mounted || actor != identity) return;
      setState(() {
        error = 'Đã lưu thành công; chưa tải được dữ liệu mới. Bấm tải lại để cập nhật.';
      });
      ScaffoldMessenger.maybeOf(context)
          ?.showSnackBar(SnackBar(content: Text(error!)));
    }
  }

  Future<void> submit() => perform((identity) async {
    final storage = await SharedPreferences.getInstance();
    final journalKey = '${pendingKey(identity)}-${reviewed!['idempotencyKey']}';
    await storage.setString(
      journalKey,
      jsonEncode({'url': reviewedUrl, 'body': reviewed, 'label': confirmation}),
    );
    if (restoredJournalKey == pendingKey(identity)) {
      await storage.remove(restoredJournalKey!);
    }
    if (!mounted || actor != identity) return;
    awaitingOutcome = true;
    dynamic receipt;
    try {
      receipt = await client.post(url(reviewedUrl!), body: reviewed!);
    } catch (e) {
      if (RegExp(r'API Error \[40[0349]\]').hasMatch(e.toString())) {
        await storage.remove(journalKey);
        if (mounted && actor == identity) awaitingOutcome = false;
      }
      rethrow;
    }
    await storage.remove(journalKey);
    if (!mounted || actor != identity) return;
    setState(() {
      message = 'Biên nhận: $receipt';
      reviewed = null;
      awaitingOutcome = false;
    });
    await refreshAfterWrite(identity);
  });

  Future<void> offset(Map<String, dynamic> debt) => perform((identity) async {
    if (awaitingOutcome) {
      throw StateError('Hãy xác định kết quả yêu cầu đang chờ trước');
    }
    final counterparty = debt['debtorUserId'] == identity
        ? debt['creditorUserId']
        : debt['debtorUserId'];
    final plan = Map<String, dynamic>.from(
      await client.get(
        url(
          '/events/${debt['eventId']}/debt-offset-proposals/preview?counterpartyUserId=$counterparty',
        ),
      ) as Map,
    );
    if (!mounted || actor != identity) return;
    setState(() {
      reviewedUrl = '/events/${debt['eventId']}/debt-offset-proposals';
      reviewed = {
        'counterpartyUserId': counterparty,
        'idempotencyKey': const Uuid().v4(),
        'expectedPlan': plan,
      };
      message =
          'Bù trừ ${plan['amount']}₫ mỗi chiều với thành viên #$counterparty. Phân bổ: ${describeAllocations(plan['allocations'])}. Không di chuyển tiền trong ví.';
      confirmation = message;
    });
  });

  Future<void> receivingWallet(Map<String, dynamic> debt) => perform((
    identity,
  ) async {
    if (source == null) throw StateError('Chọn ví nhận');
    await client.put(
      url('/debts/${debt['id']}/receiving-wallet'),
      body: {'walletId': source, 'expectedVersion': debt['version']},
    );
    if (mounted && actor == identity) {
      setState(() {
        message = 'Đã cập nhật ví nhận. Người trả cần xem lại đích thanh toán.';
      });
    }
    await refreshAfterWrite(identity);
  });

  Future<void> history(Map<String, dynamic> debt) => perform((identity) async {
    final result = await client.get(url('/debts/${debt['id']}/payments'));
    if (mounted && actor == identity) {
      setState(() {
        message = 'Biên nhận khoản nợ #${debt['id']}: $result';
      });
    }
  });

  Future<void> resolve(Map<String, dynamic> proposal, String action) =>
      perform((identity) async {
        final result = await client.post(
          url('/debt-offset-proposals/${proposal['id']}/$action'),
        );
        if (mounted && actor == identity) {
          setState(() {
            message = 'Kết quả: $result. Tải lại để xem dư nợ mới.';
          });
        }
        await refreshAfterWrite(identity);
      });

  Future<void> cancelExpense(Map<String, dynamic> debt) async {
    final identity = actor;
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Hủy giao dịch nhóm'),
        content: const Text(
          'Hủy toàn bộ giao dịch và các phần chia; hoàn số tiền đã trừ vào ví. Giao dịch đã có thanh toán hoặc bù trừ sẽ bị từ chối.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Giữ lại'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Hủy giao dịch'),
          ),
        ],
      ),
    );
    if (ok != true || !mounted || actor != identity) return;
    await perform((identity) async {
      await client.delete(url('/transactions/${debt['transactionId']}'));
      if (mounted && actor == identity) {
        setState(() {
          message = 'Đã hủy giao dịch. Tải lại để xem số liệu mới.';
        });
      }
      await refreshAfterWrite(identity);
    });
  }

  @override
  void dispose() {
    email.dispose();
    amount.dispose();
    super.dispose();
  }

  String describeAllocations(dynamic value) => (value as List)
      .map((a) => 'Nợ #${a['debtId']}: ${a['amount']}₫')
      .join('; ');

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(
      title: const Text('Thanh toán & công nợ'),
      actions: [
        IconButton(
          onPressed: busy ? null : load,
          icon: const Icon(Icons.refresh),
        ),
      ],
    ),
    body: actor == null
        ? const Center(child: Text('Vui lòng đăng nhập'))
        : ListView(
            padding: const EdgeInsets.all(16),
            children: [
              if (busy) const LinearProgressIndicator(),
              if (error != null)
                Text(
                  error!,
                  style: TextStyle(color: Theme.of(context).colorScheme.error),
                ),
              if (reviewed == null && message != null) SelectableText(message!),
              if (reviewed != null && confirmation != null)
                SelectableText(confirmation!),
              if (reviewed != null)
                Wrap(
                  children: [
                    FilledButton(
                      onPressed: busy ? null : submit,
                      child: const Text('Đồng ý và gửi / thử lại cùng yêu cầu'),
                    ),
                    TextButton(
                      onPressed: busy || awaitingOutcome
                          ? null
                          : () => setState(() {
                              reviewed = null;
                              message = null;
                            }),
                      child: const Text('Đóng bản xem trước'),
                    ),
                  ],
                ),
              DropdownButtonFormField<int>(
                key: ValueKey(source),
                initialValue: source,
                decoration: const InputDecoration(
                  labelText: 'Ví của bạn (ví nguồn / ví nhận)',
                ),
                items: wallets
                    .map(
                      (w) => DropdownMenuItem<int>(
                        value: w['id'] as int,
                        child: Text('${w['name']} · ${w['balance']}₫'),
                      ),
                    )
                    .toList(),
                onChanged: busy || awaitingOutcome
                    ? null
                    : (v) => setState(() {
                        source = v;
                        reviewed = null;
                        message = null;
                      }),
              ),
              TextField(
                controller: email,
                enabled: !busy && !awaitingOutcome,
                decoration: const InputDecoration(
                  labelText: 'Email người nhận chuyển tự do',
                ),
              ),
              TextField(
                controller: amount,
                enabled: !busy && !awaitingOutcome,
                keyboardType: TextInputType.number,
                decoration: const InputDecoration(
                  labelText: 'Số tiền VND nguyên; lần trả thứ ba phải trả hết',
                ),
              ),
              FilledButton(
                onPressed: busy ? null : () => reviewPayment(),
                child: const Text('Xem trước chuyển tiền'),
              ),
              for (final d in debts)
                Card(
                  child: Padding(
                    padding: const EdgeInsets.all(12),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Nợ #${d['id']}: #${d['debtorUserId']} → #${d['creditorUserId']} · còn ${d['remainingAmount']}₫ · đã trả ${d['paymentCount']}/3 lần',
                        ),
                        if (widget.ownerId == actor)
                          TextButton(
                            onPressed: busy ? null : () => cancelExpense(d),
                            child: const Text('Hủy giao dịch gốc (owner)'),
                          ),
                        if (d['debtorUserId'] == actor ||
                            d['creditorUserId'] == actor)
                          Wrap(
                            spacing: 8,
                            children: [
                              TextButton(
                                onPressed: busy ? null : () => history(d),
                                child: const Text('Biên nhận'),
                              ),
                              if (d['remainingAmount'] > 0) ...[
                                if (d['debtorUserId'] == actor)
                                  TextButton(
                                    onPressed: busy
                                        ? null
                                        : () => reviewPayment(d),
                                    child: const Text('Xem trước trả nợ'),
                                  ),
                                if (d['creditorUserId'] == actor)
                                  TextButton(
                                    onPressed: busy
                                        ? null
                                        : () => receivingWallet(d),
                                    child: const Text(
                                      'Dùng ví đã chọn để nhận',
                                    ),
                                  ),
                                TextButton(
                                  onPressed: busy ? null : () => offset(d),
                                  child: const Text('Đề xuất bù trừ'),
                                ),
                              ],
                            ],
                          ),
                      ],
                    ),
                  ),
                ),
              for (final p in proposals)
                Card(
                  child: Padding(
                    padding: const EdgeInsets.all(12),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Đề xuất #${p['id']} · ${p['status']} · ${p['amount']}₫ mỗi chiều',
                        ),
                        Text(
                          'Phân bổ đã đồng ý: ${describeAllocations(p['allocations'])}',
                        ),
                        if (p['status'] == 'PENDING')
                          Wrap(
                            children: [
                              if (p['counterpartyUserId'] == actor) ...[
                                TextButton(
                                  onPressed: busy
                                      ? null
                                      : () => resolve(p, 'accept'),
                                  child: const Text('Đồng ý đúng phân bổ này'),
                                ),
                                TextButton(
                                  onPressed: busy
                                      ? null
                                      : () => resolve(p, 'reject'),
                                  child: const Text('Từ chối'),
                                ),
                              ],
                              if (p['proposerUserId'] == actor)
                                TextButton(
                                  onPressed: busy
                                      ? null
                                      : () => resolve(p, 'cancel'),
                                  child: const Text('Hủy đề xuất'),
                                ),
                            ],
                          ),
                      ],
                    ),
                  ),
                ),
              const Text('100 biên nhận gần nhất của bạn'),
              for (final r in receipts)
                ListTile(
                  title: Text('Biên nhận #${r['id']} · ${r['amount']}₫'),
                  subtitle: Text(
                    '#${r['senderUserId']} → #${r['recipientUserId']} · ${r['createdAt']} · ${r['debtId'] == null ? 'Chuyển tự do' : 'Nợ #${r['debtId']}'}',
                  ),
                ),
            ],
          ),
  );
}
