import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:drift/drift.dart' show Value;
import 'package:uuid/uuid.dart';

import '../../core/app_colors.dart';
import '../../core/neo_theme.dart';
import '../../core/providers.dart';
import '../../core/utils.dart';
import '../../data/database/app_database.dart';
import '../sales/sales_provider.dart';
import '../shared/widgets.dart';
import 'customers_provider.dart';
import 'payments_provider.dart';

class CustomersScreen extends ConsumerWidget {
  const CustomersScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final customersAsync = ref.watch(customersProvider);
    ref.watch(exitOrdersProvider); // refresh when orders change
    ref.watch(paymentsProvider); // refresh when payments change
    final db = ref.watch(databaseProvider);
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final neo = NeoTheme(isDark);

    return AppScreenLayout(
      title: 'العملاء',
      neo: neo,
      countLabel: customersAsync.maybeWhen(
        data: (c) => '${c.length} عميل',
        orElse: () => null,
      ),
      actions: [
        AppHeaderButton(
          label: 'تنظيف دفعات معلقة',
          icon: Icons.cleaning_services,
          neo: neo,
          onTap: () async {
            final db = ref.read(databaseProvider);
            final n = await db.clearOrphanedOrderPayments();
            if (context.mounted) {
              if (n > 0) {
                context.showSuccess('تم حذف $n دفعة معلقة ✓');
                ref.invalidate(customersProvider);
              } else {
                context.showError('لا توجد دفعات معلقة');
              }
            }
          },
        ),
        AppHeaderButton(
          label: 'إضافة عميل',
          icon: Icons.person_add,
          onTap: () => _showCustomerDialog(context, ref),
          neo: neo,
        ),
      ],
      body: customersAsync.when(
        loading: () => const AppLoading(),
        error: (e, _) => Center(child: Text('خطأ: $e')),
        data: (customers) {
          if (customers.isEmpty) {
            return AppEmptyState(
              icon: Icons.people_outlined,
              title: 'لا يوجد عملاء بعد',
              subtitle: 'اضغط + لإضافة عميل جديد',
              neo: neo,
            );
          }
          return Padding(
            padding: const EdgeInsets.all(16),
            child: FutureBuilder<List<_CustomerRow>>(
              future: _loadCustomerRows(db, customers),
              builder: (ctx, snap) {
                if (!snap.hasData) return const AppLoading();
                final rows = snap.data!;
                return AppDataTable(
                  neo: neo,
                  scrollVertical: true,
                  columns: [
                    cCol('#'),
                    cCol('الاسم'),
                    cCol('رقم الهاتف'),
                    cCol('العنوان'),
                    cCol('عدد الطلبات'),
                    cCol('إجمالي المشتريات'),
                    cCol('إجمالي المدفوع'),
                    cCol('الرصيد المستحق'),
                    cCol('إجراءات'),
                  ],
                  rows: rows.asMap().entries.map((entry) {
                    final i = entry.key;
                    final r = entry.value;
                    return DataRow(
                      cells: [
                        cCellText('${i + 1}'),
                        cCellText(
                          r.customer.name,
                          style: TextStyle(
                            fontWeight: FontWeight.bold,
                            color: neo.text,
                          ),
                        ),
                        cCellText(
                          r.customer.phone.isEmpty ? '-' : r.customer.phone,
                        ),
                        cCellText(
                          r.customer.address.isEmpty ? '-' : r.customer.address,
                        ),
                        cCellText('${r.orderCount}'),
                        cCellText(formatCurrency(r.totalSales)),
                        cCellText(formatCurrency(r.totalPayments)),
                        cCell(
                          BalanceChip(
                            balance: r.balance,
                            neo: neo,
                            formatter: formatCurrency,
                          ),
                        ),
                        DataCell(
                          Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              IconButton(
                                icon: const Icon(
                                  Icons.receipt_long,
                                  color: Colors.blue,
                                  size: 20,
                                ),
                                tooltip: 'كشف الحساب',
                                onPressed: () =>
                                    _showLedger(context, ref, r.customer),
                              ),
                              IconButton(
                                icon: const Icon(
                                  Icons.payment,
                                  color: Colors.green,
                                  size: 20,
                                ),
                                tooltip: 'تسجيل دفعة',
                                onPressed: () => _showPaymentDialog(
                                  context,
                                  ref,
                                  r.customer,
                                ),
                              ),
                              IconButton(
                                icon: const Icon(
                                  Icons.edit,
                                  color: Colors.orange,
                                  size: 20,
                                ),
                                tooltip: 'تعديل',
                                onPressed: () => _showCustomerDialog(
                                  context,
                                  ref,
                                  existing: r.customer,
                                ),
                              ),
                              IconButton(
                                icon: const Icon(
                                  Icons.delete,
                                  color: Colors.red,
                                  size: 20,
                                ),
                                tooltip: 'حذف',
                                onPressed: () =>
                                    _confirmDelete(context, ref, r.customer),
                              ),
                            ],
                          ),
                        ),
                      ],
                    );
                  }).toList(),
                );
              },
            ),
          );
        },
      ),
    );
  }

  // ── Helpers ──────────────────────────────────────────────────────────────

  Future<List<_CustomerRow>> _loadCustomerRows(
    AppDatabase db,
    List<Customer> customers,
  ) async {
    final rows = <_CustomerRow>[];
    for (final c in customers) {
      final orders = await db.getOrdersForCustomer(c.id);
      final payments = await db.getPaymentsForCustomer(c.id);
      rows.add(
        _CustomerRow(
          customer: c,
          orderCount: orders.length,
          totalSales: orders.fold(0, (s, o) => s + o.totalAmount),
          totalPayments: payments.fold(0, (s, p) => s + p.amount),
        ),
      );
    }
    return rows;
  }

  // ── Dialogs ──────────────────────────────────────────────────────────────

  void _showLedger(BuildContext context, WidgetRef ref, Customer customer) {
    final db = ref.read(databaseProvider);
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final neo = NeoTheme(isDark);

    showDialog(
      context: context,
      builder: (ctx) => Dialog(
        backgroundColor: neo.bg,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        child: ConstrainedBox(
          constraints: BoxConstraints(
            maxWidth: 750,
            maxHeight: MediaQuery.of(context).size.height * 0.85,
          ),
          child: Padding(
            padding: const EdgeInsets.all(24),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                // ── Header ─────────────────────────────────────────────────
                Row(
                  children: [
                    Icon(Icons.receipt_long, size: 28, color: neo.text),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        'كشف حساب: ${customer.name}',
                        style: TextStyle(
                          fontSize: 20,
                          fontWeight: FontWeight.bold,
                          color: neo.text,
                        ),
                      ),
                    ),
                    FutureBuilder<double>(
                      future: db.getCustomerBalance(customer.id),
                      builder: (_, snap) {
                        final bal = snap.data ?? 0;
                        final isOwed = bal > 0;
                        return Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 12,
                            vertical: 6,
                          ),
                          decoration: BoxDecoration(
                            color:
                                (isOwed ? AppColors.danger : AppColors.success)
                                    .withAlpha(isDark ? 40 : 25),
                            borderRadius: BorderRadius.circular(10),
                            border: Border.all(
                              color:
                                  (isOwed
                                          ? AppColors.danger
                                          : AppColors.success)
                                      .withAlpha(80),
                            ),
                          ),
                          child: Text(
                            isOwed
                                ? 'مستحق: ${formatCurrency(bal)}'
                                : 'مسدد بالكامل',
                            style: TextStyle(
                              fontWeight: FontWeight.bold,
                              fontSize: 13,
                              color: isOwed
                                  ? AppColors.danger
                                  : AppColors.success,
                            ),
                          ),
                        );
                      },
                    ),
                    const SizedBox(width: 8),
                    IconButton(
                      icon: Icon(Icons.close, color: neo.textSub),
                      onPressed: () => Navigator.pop(ctx),
                    ),
                  ],
                ),
                Divider(color: neo.divider),

                // ── Ledger table ────────────────────────────────────────────
                Expanded(
                  child: FutureBuilder(
                    future: Future.wait([
                      db.getOrdersForCustomer(customer.id),
                      db.getPaymentsForCustomer(customer.id),
                    ]),
                    builder: (_, snap) {
                      if (!snap.hasData) return const AppLoading();
                      final orders = snap.data![0] as List<ExitOrder>;
                      final payments = snap.data![1] as List<CustomerPayment>;

                      final entries = <_LedgerEntry>[
                        for (final o in orders)
                          _LedgerEntry(
                            date: o.orderDate,
                            type: 'بيع',
                            debit: o.totalAmount,
                            credit: 0,
                            description: 'أمر بيع',
                            discountAmount: o.discountAmount,
                            discountType: o.discountType,
                          ),
                        for (final p in payments)
                          _LedgerEntry(
                            date: p.paymentDate,
                            type: 'دفعة',
                            debit: 0,
                            credit: p.amount,
                            description: p.notes.isEmpty
                                ? 'دفعة نقدية'
                                : p.notes,
                          ),
                      ];
                      entries.sort((a, b) {
                        final cmp = a.date.compareTo(b.date);
                        return cmp != 0 ? cmp : b.debit.compareTo(a.debit);
                      });

                      double running = 0;
                      for (final e in entries) {
                        running += e.debit - e.credit;
                        e.balance = running;
                      }

                      if (entries.isEmpty) {
                        return Center(
                          child: Text(
                            'لا توجد حركات لهذا العميل',
                            style: TextStyle(color: neo.textSub),
                          ),
                        );
                      }

                      return SingleChildScrollView(
                        child: DataTable(
                          border: tableBorder(borderColor: neo.divider),
                          columnSpacing: 20,
                          headingRowColor: WidgetStateProperty.all(
                            isDark
                                ? AppColors.tableHeaderDark
                                : Colors.brown.shade50,
                          ),
                          dataRowColor: WidgetStateProperty.resolveWith(
                            (_) => neo.bg,
                          ),
                          headingTextStyle: TextStyle(
                            fontWeight: FontWeight.bold,
                            color: neo.text,
                            fontSize: 12,
                          ),
                          dataTextStyle: TextStyle(
                            color: neo.text,
                            fontSize: 12,
                          ),
                          columns: [
                            cCol('التاريخ'),
                            cCol('النوع'),
                            cCol('البيان'),
                            cCol('الخصم'),
                            cCol('مدين (بيع)'),
                            cCol('دائن (دفعة)'),
                            cCol('الرصيد'),
                          ],
                          rows: entries
                              .map(
                                (e) => DataRow(
                                  cells: [
                                    cCellText(formatDate(e.date)),
                                    cCell(_typeBadge(e.type, isDark)),
                                    cCellText(e.description),
                                    cCellText(
                                      e.discountAmount > 0
                                          ? '${formatCurrency(e.discountAmount)}${e.discountType == 'percent' ? ' %' : ' ج'}'
                                          : '-',
                                      style: TextStyle(
                                        color: e.discountAmount > 0
                                            ? Colors.orange
                                            : neo.textSub,
                                      ),
                                    ),
                                    cCellText(
                                      e.debit > 0
                                          ? formatCurrency(e.debit)
                                          : '-',
                                      style: const TextStyle(
                                        color: AppColors.danger,
                                      ),
                                    ),
                                    cCellText(
                                      e.credit > 0
                                          ? formatCurrency(e.credit)
                                          : '-',
                                      style: const TextStyle(
                                        color: AppColors.success,
                                      ),
                                    ),
                                    cCellText(
                                      formatCurrency(e.balance),
                                      style: TextStyle(
                                        fontWeight: FontWeight.bold,
                                        color: e.balance > 0
                                            ? AppColors.danger
                                            : AppColors.success,
                                      ),
                                    ),
                                  ],
                                ),
                              )
                              .toList(),
                        ),
                      );
                    },
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _typeBadge(String type, bool isDark) {
    final isSale = type == 'بيع';
    final color = isSale ? AppColors.warning : AppColors.success;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration: BoxDecoration(
        color: color.withAlpha(isDark ? 45 : 30),
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: color.withAlpha(80)),
      ),
      child: Text(
        type,
        style: TextStyle(
          fontSize: 12,
          fontWeight: FontWeight.bold,
          color: color,
        ),
      ),
    );
  }

  void _confirmDelete(BuildContext context, WidgetRef ref, Customer c) async {
    final ok = await showConfirmDialog(
      context,
      title: 'حذف العميل',
      content: 'هل أنت متأكد من حذف "${c.name}"؟',
    );
    if (ok && context.mounted) {
      await ref.read(databaseProvider).deleteCustomer(c.id);
    }
  }

  void _showPaymentDialog(
    BuildContext context,
    WidgetRef ref,
    Customer customer,
  ) {
    final amountCtrl = TextEditingController();
    final notesCtrl = TextEditingController();
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final neo = NeoTheme(isDark);

    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: neo.bg,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        title: Row(
          children: [
            const Icon(Icons.payments, color: AppColors.success),
            const SizedBox(width: 8),
            Expanded(
              child: Text(
                'تسجيل دفعة — ${customer.name}',
                style: TextStyle(fontSize: 15, color: neo.text),
              ),
            ),
          ],
        ),
        content: SizedBox(
          width: 400,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              // Balance chip — theme-aware
              FutureBuilder<double>(
                future: ref
                    .read(databaseProvider)
                    .getCustomerBalance(customer.id),
                builder: (_, snap) {
                  final bal = snap.data ?? 0;
                  final isOwed = bal > 0;
                  final color = isOwed ? AppColors.danger : AppColors.success;
                  return Container(
                    width: double.infinity,
                    padding: const EdgeInsets.symmetric(
                      horizontal: 14,
                      vertical: 10,
                    ),
                    decoration: BoxDecoration(
                      color: color.withAlpha(isDark ? 40 : 25),
                      borderRadius: BorderRadius.circular(10),
                      border: Border.all(color: color.withAlpha(80)),
                    ),
                    child: Row(
                      children: [
                        Icon(
                          Icons.account_balance_wallet,
                          color: color,
                          size: 18,
                        ),
                        const SizedBox(width: 8),
                        Text(
                          'الرصيد الحالي: ',
                          style: TextStyle(fontSize: 13, color: neo.textSub),
                        ),
                        Text(
                          formatCurrency(bal),
                          style: TextStyle(
                            fontSize: 13,
                            fontWeight: FontWeight.bold,
                            color: color,
                          ),
                        ),
                      ],
                    ),
                  );
                },
              ),
              const SizedBox(height: 16),
              TextField(
                controller: amountCtrl,
                keyboardType: TextInputType.number,
                autofocus: true,
                decoration: const InputDecoration(
                  labelText: 'المبلغ *',
                  prefixIcon: Icon(Icons.payments),
                ),
              ),
              const SizedBox(height: 12),
              TextField(
                controller: notesCtrl,
                decoration: const InputDecoration(
                  labelText: 'ملاحظات',
                  prefixIcon: Icon(Icons.notes),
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
            label: const Text('تسجيل'),
            onPressed: () async {
              final amount = parseNum(amountCtrl.text);
              if (amount == null || amount <= 0) {
                if (context.mounted) context.showError('أدخل مبلغاً صحيحاً');
                return;
              }
              await ref
                  .read(databaseProvider)
                  .insertPayment(
                    CustomerPaymentsCompanion(
                      id: Value(const Uuid().v4()),
                      customerId: Value(customer.id),
                      amount: Value(amount),
                      paymentDate: Value(nowMillis()),
                      notes: Value(notesCtrl.text.trim()),
                    ),
                  );
              if (ctx.mounted) Navigator.pop(ctx);
              if (context.mounted) {
                context.showSuccess(
                  'تم تسجيل الدفعة ✓ ${formatCurrency(amount)}',
                );
              }
            },
          ),
        ],
      ),
    ).then((_) {
      amountCtrl.dispose();
      notesCtrl.dispose();
    });
  }

  void _showCustomerDialog(
    BuildContext context,
    WidgetRef ref, {
    Customer? existing,
  }) {
    final nameCtrl = TextEditingController(text: existing?.name ?? '');
    final phoneCtrl = TextEditingController(text: existing?.phone ?? '');
    final addressCtrl = TextEditingController(text: existing?.address ?? '');
    final notesCtrl = TextEditingController(text: existing?.notes ?? '');

    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(existing == null ? 'إضافة عميل جديد' : 'تعديل العميل'),
        content: SizedBox(
          width: 400,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextField(
                controller: nameCtrl,
                decoration: const InputDecoration(
                  labelText: 'اسم العميل *',
                  prefixIcon: Icon(Icons.person),
                ),
              ),
              const SizedBox(height: 12),
              TextField(
                controller: phoneCtrl,
                keyboardType: TextInputType.phone,
                decoration: const InputDecoration(
                  labelText: 'رقم الهاتف',
                  prefixIcon: Icon(Icons.phone),
                ),
              ),
              const SizedBox(height: 12),
              TextField(
                controller: addressCtrl,
                decoration: const InputDecoration(
                  labelText: 'العنوان',
                  prefixIcon: Icon(Icons.location_on),
                ),
              ),
              const SizedBox(height: 12),
              TextField(
                controller: notesCtrl,
                decoration: const InputDecoration(
                  labelText: 'ملاحظات',
                  prefixIcon: Icon(Icons.notes),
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
          ElevatedButton(
            onPressed: () async {
              if (nameCtrl.text.isEmpty) {
                if (context.mounted) context.showError('اسم العميل مطلوب');
                return;
              }
              final db = ref.read(databaseProvider);
              final phone = phoneCtrl.text.trim();
              if (phone.isNotEmpty) {
                final dup = await db.getCustomerByPhone(phone);
                if (dup != null && dup.id != (existing?.id ?? '')) {
                  if (context.mounted) {
                    context.showError(
                      'رقم التليفون مستخدم بالفعل للعميل: ${dup.name}',
                    );
                  }
                  return;
                }
              }
              final id = existing?.id ?? const Uuid().v4();
              final entry = CustomersCompanion(
                id: Value(id),
                name: Value(nameCtrl.text.trim()),
                phone: Value(phone),
                address: Value(addressCtrl.text.trim()),
                notes: Value(notesCtrl.text.trim()),
                createdAt: Value(existing?.createdAt ?? nowMillis()),
              );
              if (existing == null) {
                await db.insertCustomer(entry);
              } else {
                await db.updateCustomer(entry);
              }
              if (ctx.mounted) Navigator.pop(ctx);
            },
            child: Text(existing == null ? 'إضافة' : 'حفظ'),
          ),
        ],
      ),
    ).then((_) {
      nameCtrl.dispose();
      phoneCtrl.dispose();
      addressCtrl.dispose();
      notesCtrl.dispose();
    });
  }
}

// ── Data models ──────────────────────────────────────────────────────────────

class _CustomerRow {
  final Customer customer;
  final int orderCount;
  final double totalSales, totalPayments;
  double get balance => totalSales - totalPayments;

  const _CustomerRow({
    required this.customer,
    required this.orderCount,
    required this.totalSales,
    required this.totalPayments,
  });
}

class _LedgerEntry {
  final int date;
  final String type, description, discountType;
  final double debit, credit, discountAmount;
  double balance = 0;

  _LedgerEntry({
    required this.date,
    required this.type,
    required this.debit,
    required this.credit,
    required this.description,
    this.discountAmount = 0,
    this.discountType = 'none',
  });
}
