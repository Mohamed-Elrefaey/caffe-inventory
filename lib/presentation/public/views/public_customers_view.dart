/// Public Customers View — العملاء (قراءة + كشف حساب + تسجيل دفعة)
library;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:drift/drift.dart' show Value;
import 'package:uuid/uuid.dart';

import '../../../core/app_colors.dart';
import '../../../core/neo_theme.dart';
import '../../../core/providers.dart'
    show databaseProvider, publicRefreshProvider, triggerPublicRefresh;
import '../../../core/utils.dart';
import '../../../data/database/app_database.dart';
import '../../shared/widgets.dart';

class PublicCustomersView extends ConsumerStatefulWidget {
  const PublicCustomersView({super.key});

  @override
  ConsumerState<PublicCustomersView> createState() =>
      _PublicCustomersViewState();
}

class _PublicCustomersViewState extends ConsumerState<PublicCustomersView> {
  final _search = TextEditingController();
  String _query = '';

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final db = ref.watch(databaseProvider);
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final neo = NeoTheme(isDark);
    ref.watch(publicRefreshProvider); // auto-rebuild when any data changes

    return AppScreenLayout(
      title: 'العملاء',
      neo: neo,
      body: Column(
        children: [
          // Search bar
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 8),
            child: NeoBox(
              neo: neo,
              inset: true,
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
              radius: 12,
              child: Row(
                children: [
                  Icon(Icons.search, size: 18, color: neo.textSub),
                  const SizedBox(width: 8),
                  Expanded(
                    child: TextField(
                      controller: _search,
                      onChanged: (v) =>
                          setState(() => _query = v.toLowerCase().trim()),
                      decoration: InputDecoration(
                        hintText: 'ابحث بالاسم أو التليفون…',
                        hintStyle: TextStyle(fontSize: 13, color: neo.textSub),
                        border: InputBorder.none,
                        isDense: true,
                      ),
                      style: TextStyle(color: neo.text, fontSize: 13),
                    ),
                  ),
                  if (_query.isNotEmpty)
                    GestureDetector(
                      onTap: () {
                        _search.clear();
                        setState(() => _query = '');
                      },
                      child: Icon(Icons.close, size: 16, color: neo.textSub),
                    ),
                ],
              ),
            ),
          ),

          // Customer list
          Expanded(
            child: FutureBuilder<List<Customer>>(
              future: db.getAllCustomers(),
              builder: (_, snap) {
                if (!snap.hasData) return const AppLoading();
                final all = snap.data!;
                final list = _query.isEmpty
                    ? all
                    : all
                          .where(
                            (c) =>
                                c.name.toLowerCase().contains(_query) ||
                                c.phone.contains(_query),
                          )
                          .toList();
                if (list.isEmpty) {
                  return AppEmptyState(
                    icon: Icons.person_search,
                    title: 'لا يوجد عملاء مطابقون',
                    neo: neo,
                  );
                }
                return ListView.builder(
                  padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
                  itemCount: list.length,
                  itemBuilder: (_, i) => _CustomerCard(
                    customer: list[i],
                    neo: neo,
                    isDark: isDark,
                  ),
                );
              },
            ),
          ),
        ],
      ),
    );
  }
}

// ─── Customer Card ─────────────────────────────────────────────────────────────

class _CustomerCard extends ConsumerWidget {
  final Customer customer;
  final NeoTheme neo;
  final bool isDark;
  const _CustomerCard({
    required this.customer,
    required this.neo,
    required this.isDark,
  });

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final db = ref.watch(databaseProvider);
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: FutureBuilder<double>(
        future: db.getCustomerBalance(customer.id),
        builder: (_, bSnap) {
          final balance = bSnap.data ?? 0;
          return NeoBox(
            neo: neo,
            padding: EdgeInsets.zero,
            radius: 14,
            child: Theme(
              data: Theme.of(context).copyWith(dividerColor: neo.divider),
              child: ExpansionTile(
                backgroundColor: Colors.transparent,
                collapsedBackgroundColor: Colors.transparent,
                shape: const Border(),
                collapsedShape: const Border(),
                tilePadding: const EdgeInsets.symmetric(
                  horizontal: 14,
                  vertical: 8,
                ),
                leading: Container(
                  width: 42,
                  height: 42,
                  decoration: BoxDecoration(
                    color: AppColors.coffee.withAlpha(25),
                    shape: BoxShape.circle,
                  ),
                  child: const Icon(
                    Icons.person,
                    color: AppColors.coffee,
                    size: 22,
                  ),
                ),
                title: Text(
                  customer.name,
                  style: TextStyle(
                    fontWeight: FontWeight.bold,
                    fontSize: 16,
                    color: neo.text,
                  ),
                ),
                subtitle: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    if (customer.phone.isNotEmpty)
                      Text(
                        customer.phone,
                        style: TextStyle(fontSize: 14, color: neo.textSub),
                      ),
                  ],
                ),
                trailing: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    BalanceChip(
                      balance: balance,
                      neo: neo,
                      formatter: formatCurrency,
                    ),
                    const Icon(Icons.expand_more),
                  ],
                ),
                children: [
                  Container(height: 1, color: neo.divider),
                  _CustomerDetail(
                    customer: customer,
                    balance: balance,
                    neo: neo,
                    isDark: isDark,
                  ),
                ],
              ),
            ),
          );
        },
      ),
    );
  }
}

// ─── Customer Detail (statement + payment) ───────────────────────────────────

class _CustomerDetail extends ConsumerWidget {
  final Customer customer;
  final double balance;
  final NeoTheme neo;
  final bool isDark;
  const _CustomerDetail({
    required this.customer,
    required this.balance,
    required this.neo,
    required this.isDark,
  });

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final db = ref.watch(databaseProvider);
    return Padding(
      padding: const EdgeInsets.all(14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          // ── Register payment button / already paid message ────────────
          if (balance > 0) ...[
            ElevatedButton.icon(
              icon: const Icon(Icons.payments, size: 18),
              label: const Text('تسجيل دفعة'),
              style: ElevatedButton.styleFrom(
                backgroundColor: AppColors.success,
                foregroundColor: Colors.white,
                padding: const EdgeInsets.symmetric(vertical: 10),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(10),
                ),
              ),
              onPressed: () => _showPaymentDialog(context, ref),
            ),
            const SizedBox(height: 12),
          ] else ...[
            GestureDetector(
              onTap: () => _showPaymentDialog(context, ref, isCredit: true),
              child: Container(
                padding: const EdgeInsets.symmetric(
                  vertical: 10,
                  horizontal: 12,
                ),
                decoration: BoxDecoration(
                  color: AppColors.success.withAlpha(25),
                  borderRadius: BorderRadius.circular(10),
                  border: Border.all(color: AppColors.success.withAlpha(80)),
                ),
                child: const Row(
                  children: [
                    Icon(
                      Icons.check_circle_outline,
                      color: AppColors.success,
                      size: 18,
                    ),
                    SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        'العميل مسدد بالكامل',
                        style: TextStyle(
                          color: AppColors.success,
                          fontWeight: FontWeight.bold,
                          fontSize: 13,
                        ),
                      ),
                    ),
                    Text(
                      '+ دفعة تحت الحساب',
                      style: TextStyle(fontSize: 11, color: AppColors.info),
                    ),
                    SizedBox(width: 4),
                    Icon(
                      Icons.add_circle_outline,
                      color: AppColors.info,
                      size: 16,
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 12),
          ],

          // ── Statement label ───────────────────────────────────────────
          Row(
            children: [
              Icon(Icons.receipt_long, size: 18, color: neo.textSub),
              const SizedBox(width: 6),
              Text(
                'كشف الحساب',
                style: TextStyle(
                  fontWeight: FontWeight.bold,
                  fontSize: 15,
                  color: neo.text,
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),

          // ── Statement table (order-centric with FIFO payment allocation) ──
          FutureBuilder(
            future: Future.wait([
              db.getOrdersForCustomer(customer.id),
              db.getPaymentsForCustomer(customer.id),
            ]),
            builder: (_, snap) {
              if (!snap.hasData) return const AppLoading();
              final orders = (snap.data![0] as List<ExitOrder>)
                ..sort((a, b) => a.orderDate.compareTo(b.orderDate));
              final payments = (snap.data![1] as List<CustomerPayment>)
                ..sort((a, b) => a.paymentDate.compareTo(b.paymentDate));

              if (orders.isEmpty && payments.isEmpty) {
                return Padding(
                  padding: const EdgeInsets.all(12),
                  child: Text(
                    'لا توجد معاملات',
                    style: TextStyle(color: neo.textSub, fontSize: 14),
                  ),
                );
              }

              // ── Correct FIFO allocation ─────────────────────────────────
              // Model: all credit events (CustomerPayments + order.paidAmount) are
              // processed in date order. Each credit event is first applied to its
              // own order (if it came from an order), then any excess is applied
              // to the OLDEST still-outstanding order.
              //
              // This correctly handles: Order 2 paid 1000 for a 450 order →
              // the 550 excess reduces Order 1's outstanding balance.

              // Build credit events list (sorted by date)
              final creditEvents =
                  <
                      ({
                        int date,
                        double amount,
                        String label,
                        String?
                        fromOrderId, // non-null if this is an order's paidAmount
                        CustomerPayment?
                        pay, // non-null if this is a CustomerPayment
                      })
                    >[
                      // Order initial payments
                      ...orders
                          .asMap()
                          .entries
                          .where((e) => e.value.paidAmount > 0.01)
                          .map(
                            (e) => (
                              date: e.value.orderDate,
                              amount: e.value.paidAmount,
                              label: 'دفع مع الطلبية #${e.key + 1}',
                              fromOrderId: e.value.id,
                              pay: null,
                            ),
                          ),
                      // CustomerPayments — نستبعد الدفعات المرتبطة بطلبية (exitOrderId != null)
                      // لأنها محسوبة بالفعل ضمن order.paidAmount أعلاه (لا نضاعف الحساب)
                      ...payments
                          .where((p) => p.exitOrderId == null)
                          .map(
                            (p) => (
                              date: p.paymentDate,
                              amount: p.amount,
                              label: p.notes.isNotEmpty ? p.notes : 'دفعة',
                              fromOrderId: null,
                              pay: p,
                            ),
                          ),
                    ]
                    ..sort((a, b) {
                      final d = a.date.compareTo(b.date);
                      // When same date: order's own paidAmount comes before CustomerPayments
                      if (d != 0) return d;
                      if (a.fromOrderId != null && b.fromOrderId == null) {
                        return -1;
                      }
                      if (a.fromOrderId == null && b.fromOrderId != null) {
                        return 1;
                      }
                      return 0;
                    });

              // Outstanding balance per order (starts at totalAmount)
              final outstanding = <String, double>{
                for (final o in orders) o.id: o.totalAmount,
              };
              // Allocations per order: list of (label, date, applied amount)
              final allocations =
                  <
                    String,
                    List<
                      ({
                        String label,
                        int date,
                        double applied,
                        CustomerPayment? pay,
                      })
                    >
                  >{for (final o in orders) o.id: []};
              // Unallocated credit (after all orders settled)
              double unallocatedCredit = 0;

              for (final credit in creditEvents) {
                double rem = credit.amount;

                // 1. If this is an order's initial payment → apply to that order first
                if (credit.fromOrderId != null) {
                  final oid = credit.fromOrderId!;
                  final owe = outstanding[oid] ?? 0;
                  if (owe > 0.01 && rem > 0.01) {
                    final apply = rem < owe ? rem : owe;
                    outstanding[oid] = owe - apply;
                    rem -= apply;
                    allocations[oid]!.add((
                      label: credit.label,
                      date: credit.date,
                      applied: apply,
                      pay: null,
                    ));
                  }
                }

                // 2. Remaining credit → apply to oldest outstanding orders (FIFO)
                for (final o in orders) {
                  if (rem <= 0.01) break;
                  if (credit.fromOrderId == o.id) {
                    continue; // already handled above
                  }
                  final owe = outstanding[o.id] ?? 0;
                  if (owe <= 0.01) continue;
                  final apply = rem < owe ? rem : owe;
                  outstanding[o.id] = owe - apply;
                  rem -= apply;
                  allocations[o.id]!.add((
                    label: credit.label,
                    date: credit.date,
                    applied: apply,
                    pay: credit.pay,
                  ));
                }

                // 3. Any leftover after all orders = unallocated credit
                if (rem > 0.01) unallocatedCredit += rem;
              }

              return Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  ...List.generate(orders.length, (oi) {
                    final o = orders[oi];
                    final alloc = allocations[o.id]!;
                    final totalPaid = alloc.fold<double>(
                      0,
                      (s, a) => s + a.applied,
                    );
                    final netRemaining = outstanding[o.id]!;
                    final isPaid = netRemaining <= 0.01;
                    final isPartial = !isPaid && totalPaid > 0;
                    final statusColor = isPaid
                        ? AppColors.success
                        : isPartial
                        ? AppColors.warning
                        : AppColors.danger;
                    final statusLabel = isPaid
                        ? 'مسدد ✓'
                        : isPartial
                        ? 'جزئي'
                        : 'آجل';

                    return Container(
                      margin: const EdgeInsets.only(bottom: 12),
                      decoration: BoxDecoration(
                        color: statusColor.withAlpha(isDark ? 15 : 8),
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(color: statusColor.withAlpha(55)),
                      ),
                      child: Theme(
                        data: Theme.of(
                          context,
                        ).copyWith(dividerColor: Colors.transparent),
                        child: ExpansionTile(
                          tilePadding: const EdgeInsets.symmetric(
                            horizontal: 14,
                            vertical: 6,
                          ),
                          childrenPadding: const EdgeInsets.fromLTRB(
                            14,
                            0,
                            14,
                            14,
                          ),
                          backgroundColor: Colors.transparent,
                          collapsedBackgroundColor: Colors.transparent,
                          shape: const Border(),
                          collapsedShape: const Border(),
                          // Header
                          leading: Container(
                            width: 40,
                            height: 40,
                            decoration: BoxDecoration(
                              color: statusColor.withAlpha(25),
                              shape: BoxShape.circle,
                            ),
                            child: Icon(
                              Icons.receipt_long,
                              color: statusColor,
                              size: 20,
                            ),
                          ),
                          title: Row(
                            children: [
                              Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 9,
                                  vertical: 3,
                                ),
                                decoration: BoxDecoration(
                                  color: AppColors.danger.withAlpha(30),
                                  borderRadius: BorderRadius.circular(7),
                                ),
                                child: Text(
                                  'طلبية #${oi + 1}',
                                  style: const TextStyle(
                                    fontSize: 13,
                                    fontWeight: FontWeight.bold,
                                    color: AppColors.danger,
                                  ),
                                ),
                              ),
                              const SizedBox(width: 10),
                              Text(
                                formatDate(o.orderDate),
                                style: TextStyle(
                                  fontSize: 13,
                                  color: neo.textSub,
                                ),
                              ),
                            ],
                          ),
                          subtitle: Padding(
                            padding: const EdgeInsets.only(top: 4),
                            child: Row(
                              children: [
                                Text(
                                  formatCurrency(o.totalAmount),
                                  style: const TextStyle(
                                    fontSize: 15,
                                    fontWeight: FontWeight.bold,
                                    color: AppColors.danger,
                                  ),
                                ),
                                const Spacer(),
                                Container(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 8,
                                    vertical: 3,
                                  ),
                                  decoration: BoxDecoration(
                                    color: statusColor.withAlpha(25),
                                    borderRadius: BorderRadius.circular(7),
                                    border: Border.all(
                                      color: statusColor.withAlpha(60),
                                    ),
                                  ),
                                  child: Text(
                                    statusLabel,
                                    style: TextStyle(
                                      fontSize: 12,
                                      fontWeight: FontWeight.bold,
                                      color: statusColor,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ),
                          // ── Expanded: payment table ─────────────────────
                          children: [
                            Container(
                              height: 1,
                              color: AppColors.danger.withAlpha(40),
                              margin: const EdgeInsets.only(bottom: 8),
                            ),
                            // Payment mini-table
                            _PaymentTable(
                              order: o,
                              allocations: alloc,
                              totalPaid: totalPaid,
                              netRemaining: netRemaining,
                              neo: neo,
                              isDark: isDark,
                            ),
                            const SizedBox(height: 10),
                            // Order items
                            _OrderItemsList(
                              orderId: o.id,
                              db: db,
                              neo: neo,
                              isDark: isDark,
                            ),
                          ],
                        ),
                      ),
                    );
                  }),

                  // ── Unallocated credit (رصيد دائن زيادة) ──────────────
                  if (unallocatedCredit > 0.01)
                    Container(
                      margin: const EdgeInsets.only(bottom: 8),
                      padding: const EdgeInsets.all(14),
                      decoration: BoxDecoration(
                        color: AppColors.success.withAlpha(isDark ? 20 : 10),
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(
                          color: AppColors.success.withAlpha(55),
                        ),
                      ),
                      child: Row(
                        children: [
                          const Icon(
                            Icons.savings,
                            color: AppColors.success,
                            size: 18,
                          ),
                          const SizedBox(width: 8),
                          Text(
                            'رصيد دائن متبقٍ: ',
                            style: TextStyle(
                              fontSize: 14,
                              fontWeight: FontWeight.bold,
                              color: neo.text,
                            ),
                          ),
                          Text(
                            formatCurrency(unallocatedCredit),
                            style: const TextStyle(
                              fontSize: 14,
                              fontWeight: FontWeight.bold,
                              color: AppColors.success,
                            ),
                          ),
                        ],
                      ),
                    ),
                ],
              );
            },
          ),
        ],
      ),
    );
  }

  void _showPaymentDialog(
    BuildContext context,
    WidgetRef ref, {
    bool isCredit = false,
  }) {
    final amtCtrl = TextEditingController();
    final noteCtrl = TextEditingController();

    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        title: Row(
          children: [
            Icon(
              isCredit ? Icons.savings : Icons.payments,
              color: isCredit ? AppColors.info : AppColors.success,
            ),
            const SizedBox(width: 8),
            Expanded(
              child: Text(
                isCredit
                    ? 'دفعة تحت الحساب — ${customer.name}'
                    : 'تسجيل دفعة — ${customer.name}',
                style: const TextStyle(fontSize: 15),
              ),
            ),
          ],
        ),
        content: SizedBox(
          width: 440,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              // Info banner
              NeoBox(
                neo: neo,
                inset: true,
                padding: const EdgeInsets.all(12),
                child: isCredit
                    ? Row(
                        children: [
                          const Icon(
                            Icons.info_outline,
                            color: AppColors.info,
                            size: 18,
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            child: Text(
                              'العميل مسدد بالكامل. سيُضاف المبلغ كرصيد دائن يُخصم من طلبياته القادمة.',
                              style: TextStyle(fontSize: 12, color: neo.text),
                            ),
                          ),
                        ],
                      )
                    : Row(
                        children: [
                          const Icon(
                            Icons.account_balance_wallet,
                            color: AppColors.danger,
                            size: 18,
                          ),
                          const SizedBox(width: 8),
                          Text(
                            'الرصيد الحالي: ',
                            style: TextStyle(fontSize: 13, color: neo.textSub),
                          ),
                          Text(
                            formatCurrency(balance),
                            style: const TextStyle(
                              fontSize: 13,
                              fontWeight: FontWeight.bold,
                              color: AppColors.danger,
                            ),
                          ),
                        ],
                      ),
              ),
              const SizedBox(height: 16),
              TextField(
                controller: amtCtrl,
                keyboardType: TextInputType.number,
                autofocus: true,
                decoration: const InputDecoration(
                  labelText: 'المبلغ المدفوع *',
                  prefixIcon: Icon(Icons.attach_money),
                  border: OutlineInputBorder(),
                ),
              ),
              const SizedBox(height: 12),
              TextField(
                controller: noteCtrl,
                decoration: const InputDecoration(
                  labelText: 'ملاحظة (اختياري)',
                  prefixIcon: Icon(Icons.note),
                  border: OutlineInputBorder(),
                ),
              ),
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('إلغاء'),
          ),
          ElevatedButton.icon(
            icon: const Icon(Icons.check),
            label: Text(isCredit ? 'إضافة تحت الحساب' : 'تسجيل'),
            style: ElevatedButton.styleFrom(
              backgroundColor: isCredit ? AppColors.info : AppColors.success,
              foregroundColor: Colors.white,
            ),
            onPressed: () async {
              final amount = parseNum(amtCtrl.text) ?? 0;
              if (amount <= 0) {
                if (ctx.mounted) context.showError('أدخل مبلغاً صحيحاً');
                return;
              }
              final db = ref.read(databaseProvider);
              final noteText = isCredit
                  ? (noteCtrl.text.trim().isEmpty
                        ? 'دفعة تحت الحساب'
                        : noteCtrl.text.trim())
                  : noteCtrl.text.trim();
              await db.insertPayment(
                CustomerPaymentsCompanion(
                  id: Value(const Uuid().v4()),
                  customerId: Value(customer.id),
                  amount: Value(amount),
                  paymentDate: Value(DateTime.now().millisecondsSinceEpoch),
                  notes: Value(noteText),
                ),
              );
              if (ctx.mounted) {
                Navigator.pop(ctx);
                triggerPublicRefresh(ref); // refresh all public views
                if (context.mounted) {
                  context.showSuccess(
                    isCredit
                        ? 'تم إضافة ${formatCurrency(amount)} كرصيد دائن ✓'
                        : 'تم تسجيل الدفعة ✓',
                  );
                }
              }
            },
          ),
        ],
      ),
    ).then((_) {
      amtCtrl.dispose();
      noteCtrl.dispose();
    });
  }
}

// ─── Payment Table (inside each order card) ──────────────────────────────────

class _PaymentTable extends StatelessWidget {
  final ExitOrder order;
  final List<({String label, int date, double applied, CustomerPayment? pay})>
  allocations;
  final double totalPaid;
  final double netRemaining;
  final NeoTheme neo;
  final bool isDark;

  const _PaymentTable({
    required this.order,
    required this.allocations,
    required this.totalPaid,
    required this.netRemaining,
    required this.neo,
    required this.isDark,
  });

  @override
  Widget build(BuildContext context) {
    return ClipRRect(
      borderRadius: BorderRadius.circular(10),
      child: Table(
        columnWidths: const {
          0: FlexColumnWidth(3),
          1: FlexColumnWidth(2),
          2: FlexColumnWidth(2),
        },
        children: [
          // ── Header ──────────────────────────────────────────
          TableRow(
            decoration: BoxDecoration(
              color: isDark ? AppColors.tableHeaderDark : Colors.brown.shade50,
            ),
            children: [
              _hCell('العملية'),
              _hCell('المبلغ', center: true),
              _hCell('التاريخ', center: true),
            ],
          ),
          // ── All allocated payments (already includes initial paidAmount) ──
          ...allocations.map(
            (a) => _tableRow(
              label: a.label,
              amount: a.applied,
              date: formatDate(a.date),
              color: AppColors.success,
              neo: neo,
              isDark: isDark,
            ),
          ),
          // ── Remaining footer ────────────────────────────────
          TableRow(
            decoration: BoxDecoration(
              color:
                  (netRemaining > 0.01 ? AppColors.danger : AppColors.success)
                      .withAlpha(isDark ? 35 : 18),
            ),
            children: [
              Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: 10,
                  vertical: 9,
                ),
                child: Text(
                  netRemaining > 0.01 ? 'المتبقي' : 'مسدد بالكامل ✓',
                  style: TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.bold,
                    color: netRemaining > 0.01
                        ? AppColors.danger
                        : AppColors.success,
                  ),
                ),
              ),
              Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: 10,
                  vertical: 9,
                ),
                child: Text(
                  netRemaining > 0.01 ? formatCurrency(netRemaining) : '—',
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.bold,
                    color: netRemaining > 0.01
                        ? AppColors.danger
                        : AppColors.success,
                  ),
                ),
              ),
              const SizedBox(),
            ],
          ),
        ],
      ),
    );
  }

  Widget _hCell(String text, {bool center = false}) => Padding(
    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
    child: Text(
      text,
      textAlign: center ? TextAlign.center : TextAlign.start,
      style: TextStyle(
        fontSize: 12,
        fontWeight: FontWeight.bold,
        color: neo.text,
      ),
    ),
  );

  static TableRow _tableRow({
    required String label,
    required double amount,
    required String date,
    required Color color,
    required NeoTheme neo,
    required bool isDark,
  }) => TableRow(
    decoration: BoxDecoration(
      border: Border(bottom: BorderSide(color: neo.divider, width: 0.5)),
    ),
    children: [
      Padding(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 9),
        child: Row(
          children: [
            Container(
              width: 8,
              height: 8,
              decoration: BoxDecoration(color: color, shape: BoxShape.circle),
            ),
            const SizedBox(width: 6),
            Expanded(
              child: Text(
                label,
                style: TextStyle(fontSize: 13, color: neo.text),
                overflow: TextOverflow.ellipsis,
              ),
            ),
          ],
        ),
      ),
      Padding(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 9),
        child: Text(
          formatCurrency(amount),
          textAlign: TextAlign.center,
          style: TextStyle(
            fontSize: 13,
            fontWeight: FontWeight.bold,
            color: color,
          ),
        ),
      ),
      Padding(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 9),
        child: Text(
          date,
          textAlign: TextAlign.center,
          style: TextStyle(fontSize: 12, color: neo.textSub),
        ),
      ),
    ],
  );
}

// ─── Helper: detail badge ──────────────────────────────────────────────────────

Widget _detailBadge(String label, Color color) => Container(
  padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
  decoration: BoxDecoration(
    color: color.withAlpha(20),
    borderRadius: BorderRadius.circular(7),
    border: Border.all(color: color.withAlpha(60)),
  ),
  child: Text(
    label,
    style: TextStyle(fontSize: 13, fontWeight: FontWeight.bold, color: color),
  ),
);

// ─── Order Items List ──────────────────────────────────────────────────────────

class _OrderItemsList extends ConsumerWidget {
  final String orderId;
  final AppDatabase db;
  final NeoTheme neo;
  final bool isDark;
  const _OrderItemsList({
    required this.orderId,
    required this.db,
    required this.neo,
    required this.isDark,
  });

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return FutureBuilder<List<ExitOrderItem>>(
      future: db.getItemsForOrder(orderId),
      builder: (_, snap) {
        if (!snap.hasData) return const AppLoading();
        final items = snap.data!;
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              'بنود الطلبية:',
              style: TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.bold,
                color: neo.text,
              ),
            ),
            const SizedBox(height: 6),
            ...items.map(
              (item) => FutureBuilder<List<dynamic>>(
                future: Future.wait([
                  db.getProductById(item.productId),
                  db.getBatchById(item.batchId),
                ]),
                builder: (_, pSnap) {
                  final prod = pSnap.data?[0] as Product?;
                  final batch = pSnap.data?[1] as Batche?;
                  final bagsPerCarton = batch?.bagsPerCarton ?? 1;
                  final weightPerBag = batch?.weightPerBag ?? 0.0;
                  final totalBags = item.unitType == 'carton'
                      ? (item.quantity * bagsPerCarton).toInt()
                      : item.quantity.toInt();
                  final totalKg = totalBags * weightPerBag;
                  final unitLabel = switch (item.unitType) {
                    'carton' => 'كرتونة',
                    'kilo' => 'كجم',
                    _ => 'كيس',
                  };

                  return Container(
                    margin: const EdgeInsets.only(bottom: 5),
                    padding: const EdgeInsets.symmetric(
                      horizontal: 10,
                      vertical: 8,
                    ),
                    decoration: BoxDecoration(
                      color: neo.bg,
                      borderRadius: BorderRadius.circular(8),
                      border: Border.all(color: neo.divider),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Expanded(
                              child: Text(
                                prod != null
                                    ? '${prod.category} — ${prod.type}'
                                    : '—',
                                style: TextStyle(
                                  fontSize: 14,
                                  fontWeight: FontWeight.w600,
                                  color: neo.text,
                                ),
                              ),
                            ),
                            Text(
                              formatCurrency(item.lineTotal),
                              style: const TextStyle(
                                fontSize: 15,
                                fontWeight: FontWeight.bold,
                                color: AppColors.coffee,
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 6),
                        Wrap(
                          spacing: 6,
                          runSpacing: 5,
                          children: [
                            _detailBadge(
                              '${fmtQty(item.quantity)} $unitLabel',
                              AppColors.info,
                            ),
                            if (item.unitType == 'carton') ...[
                              _detailBadge(
                                '$bagsPerCarton كيس/كرتونة',
                                Colors.indigo,
                              ),
                              _detailBadge('$totalBags كيس', Colors.purple),
                            ],
                            if (totalKg > 0)
                              _detailBadge(
                                '${totalKg.toStringAsFixed(0)} كجم',
                                Colors.teal,
                              ),
                            _detailBadge(
                              '${formatCurrency(item.unitPrice)} / $unitLabel',
                              neo.textSub,
                            ),
                          ],
                        ),
                      ],
                    ),
                  );
                },
              ),
            ),
          ],
        );
      },
    );
  }
}
