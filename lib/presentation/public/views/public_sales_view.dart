/// Public Sales View — أوامر البيع (آخر 24 ساعة + إنشاء جديد)
library;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/app_colors.dart';
import '../../../core/neo_theme.dart';
import '../../../core/providers.dart'
    show databaseProvider, publicRefreshProvider, triggerPublicRefresh;
import '../../../core/utils.dart';
import '../../../data/database/app_database.dart';
import '../../sales/sales_screen.dart';
import '../../shared/widgets.dart';

class PublicSalesView extends ConsumerStatefulWidget {
  const PublicSalesView({super.key});

  @override
  ConsumerState<PublicSalesView> createState() => _PublicSalesViewState();
}

class _PublicSalesViewState extends ConsumerState<PublicSalesView> {
  @override
  Widget build(BuildContext context) {
    final db = ref.watch(databaseProvider);
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final neo = NeoTheme(isDark);
    // Watch the shared counter — rebuilds whenever any data changes
    final refresh = ref.watch(publicRefreshProvider);

    final cutoff = DateTime.now()
        .subtract(const Duration(hours: 24))
        .millisecondsSinceEpoch;

    return AppScreenLayout(
      title: 'أوامر البيع — آخر 24 ساعة',
      neo: neo,
      actions: [
        AppHeaderButton(
          label: 'أمر بيع جديد',
          icon: Icons.add,
          neo: neo,
          onTap: () async {
            await SalesScreen.showSaleDialog(context, ref);
            if (mounted) triggerPublicRefresh(ref);
          },
        ),
      ],
      body: FutureBuilder<List<ExitOrder>>(
        key: ValueKey(refresh),
        future: db.getAllExitOrders(),
        builder: (_, snap) {
          if (!snap.hasData) return const AppLoading();
          // Filter to last 24h
          final orders = snap.data!.where((o) => o.orderDate >= cutoff).toList()
            ..sort((a, b) => b.orderDate.compareTo(a.orderDate));

          if (orders.isEmpty) {
            return AppEmptyState(
              icon: Icons.shopping_bag_outlined,
              title: 'لا توجد أوامر بيع في آخر 24 ساعة',
              neo: neo,
            );
          }

          return FutureBuilder<List<Customer>>(
            future: db.getAllCustomers(),
            builder: (_, cSnap) {
              final custMap = {for (final c in cSnap.data ?? []) c.id: c};
              return ListView.builder(
                padding: const EdgeInsets.all(16),
                itemCount: orders.length,
                itemBuilder: (_, i) => _SaleCard(
                  key: ValueKey(orders[i].id),
                  order: orders[i],
                  customer: custMap[orders[i].customerId],
                  neo: neo,
                  isDark: isDark,
                ),
              );
            },
          );
        },
      ),
    );
  }
}

// ─── Sale Card ─────────────────────────────────────────────────────────────────

class _SaleCard extends ConsumerWidget {
  final ExitOrder order;
  final Customer? customer;
  final NeoTheme neo;
  final bool isDark;
  const _SaleCard({
    super.key,
    required this.order,
    required this.customer,
    required this.neo,
    required this.isDark,
  });

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final db = ref.watch(databaseProvider);
    final remaining = order.totalAmount - order.paidAmount;
    final isCredit = remaining < -0.01; // paidAmount > totalAmount
    final isPaid = !isCredit && remaining <= 0.01;
    final isPartial = !isPaid && !isCredit && order.paidAmount > 0;

    final statusColor = isCredit
        ? AppColors.info
        : isPaid
        ? AppColors.success
        : isPartial
        ? AppColors.warning
        : AppColors.danger;
    final statusLabel = isCredit
        ? 'رصيد دائن'
        : isPaid
        ? 'مسدد'
        : isPartial
        ? 'جزئي'
        : 'آجل';

    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: NeoBox(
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
                color: statusColor.withAlpha(30),
                shape: BoxShape.circle,
              ),
              child: Icon(Icons.receipt_long, color: statusColor, size: 20),
            ),
            title: Text(
              customer?.name ?? '—',
              style: TextStyle(
                fontWeight: FontWeight.bold,
                fontSize: 16,
                color: neo.text,
              ),
            ),
            subtitle: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  formatDate(order.orderDate),
                  style: TextStyle(fontSize: 13, color: neo.textSub),
                ),
                if (customer?.phone.isNotEmpty == true)
                  Text(
                    customer!.phone,
                    style: TextStyle(fontSize: 13, color: neo.textSub),
                  ),
              ],
            ),
            trailing: Column(
              mainAxisSize: MainAxisSize.min,
              mainAxisAlignment: MainAxisAlignment.center,
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 10,
                    vertical: 2,
                  ),
                  decoration: BoxDecoration(
                    color: statusColor.withAlpha(30),
                    borderRadius: BorderRadius.circular(8),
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
                const SizedBox(height: 3),
                Text(
                  formatCurrency(order.totalAmount),
                  style: TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.bold,
                    color: neo.text,
                  ),
                ),
              ],
            ),
            children: [
              Container(height: 1, color: neo.divider),
              Padding(
                padding: const EdgeInsets.all(14),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    // Summary row
                    Wrap(
                      spacing: 8,
                      runSpacing: 6,
                      children: [
                        _chip(
                          'الإجمالي',
                          formatCurrency(order.totalAmount),
                          AppColors.info,
                          neo,
                        ),
                        if (order.discountAmount > 0)
                          _chip(
                            'خصم${order.discountType == 'percent' ? ' %' : ''}',
                            formatCurrency(order.discountAmount),
                            Colors.orange,
                            neo,
                          ),
                        _chip(
                          'مدفوع',
                          formatCurrency(order.paidAmount),
                          AppColors.success,
                          neo,
                        ),
                        _chip(
                          isCredit ? 'رصيد دائن' : 'متبقي',
                          formatCurrency(remaining.abs()),
                          isCredit
                              ? AppColors.info
                              : remaining > 0.01
                              ? AppColors.danger
                              : AppColors.success,
                          neo,
                        ),
                      ],
                    ),
                    const SizedBox(height: 10),
                    // Items list
                    FutureBuilder<List<ExitOrderItem>>(
                      future: db.getItemsForOrder(order.id),
                      builder: (_, iSnap) {
                        if (!iSnap.hasData) return const AppLoading();
                        final items = iSnap.data!;
                        return Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            // Header
                            Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 12,
                                vertical: 6,
                              ),
                              decoration: BoxDecoration(
                                color: isDark
                                    ? AppColors.tableHeaderDark
                                    : Colors.brown.shade50,
                                borderRadius: const BorderRadius.vertical(
                                  top: Radius.circular(8),
                                ),
                              ),
                              child: Row(
                                children: [
                                  Expanded(
                                    child: Text(
                                      'المنتج',
                                      style: TextStyle(
                                        fontSize: 11,
                                        fontWeight: FontWeight.bold,
                                        color: neo.text,
                                      ),
                                    ),
                                  ),
                                  SizedBox(
                                    width: 70,
                                    child: Text(
                                      'الكمية',
                                      style: TextStyle(
                                        fontSize: 11,
                                        fontWeight: FontWeight.bold,
                                        color: neo.text,
                                      ),
                                      textAlign: TextAlign.center,
                                    ),
                                  ),
                                  SizedBox(
                                    width: 60,
                                    child: Text(
                                      'سعر الوحدة',
                                      style: TextStyle(
                                        fontSize: 11,
                                        fontWeight: FontWeight.bold,
                                        color: neo.text,
                                      ),
                                      textAlign: TextAlign.center,
                                    ),
                                  ),
                                  SizedBox(
                                    width: 70,
                                    child: Text(
                                      'الإجمالي',
                                      style: TextStyle(
                                        fontSize: 11,
                                        fontWeight: FontWeight.bold,
                                        color: neo.text,
                                      ),
                                      textAlign: TextAlign.end,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            // Rows
                            ...items.map(
                              (item) => FutureBuilder<List<dynamic>>(
                                future: Future.wait([
                                  db.getProductById(item.productId),
                                  db.getBatchById(item.batchId),
                                ]),
                                builder: (_, snap) {
                                  final prod = snap.data?[0] as Product?;
                                  final batch = snap.data?[1] as Batche?;
                                  final unitPrice = item.quantity > 0
                                      ? item.lineTotal / item.quantity
                                      : item.unitPrice;
                                  final bagsPerCarton =
                                      batch?.bagsPerCarton ?? 1;
                                  final weightPerBag =
                                      batch?.weightPerBag ?? 0.0;

                                  final totalBags = item.unitType == 'carton'
                                      ? (item.quantity * bagsPerCarton).toInt()
                                      : item.quantity.toInt();
                                  final totalKg = totalBags * weightPerBag;

                                  return Container(
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 12,
                                      vertical: 10,
                                    ),
                                    decoration: BoxDecoration(
                                      color: neo.bg,
                                      border: Border(
                                        left: BorderSide(color: neo.divider),
                                        right: BorderSide(color: neo.divider),
                                        bottom: BorderSide(color: neo.divider),
                                      ),
                                    ),
                                    child: Column(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.start,
                                      children: [
                                        // Product name + line total
                                        Row(
                                          children: [
                                            Expanded(
                                              child: Text(
                                                prod != null
                                                    ? '${prod.category} — ${prod.type}'
                                                    : '—',
                                                style: TextStyle(
                                                  fontSize: 14,
                                                  color: neo.text,
                                                  fontWeight: FontWeight.w600,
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
                                        const SizedBox(height: 7),
                                        // Detail chips
                                        Wrap(
                                          spacing: 6,
                                          runSpacing: 5,
                                          children: [
                                            _detailBadge(
                                              '${fmtQty(item.quantity)} ${_unitLabel(item.unitType)}',
                                              AppColors.info,
                                            ),
                                            if (item.unitType == 'carton') ...[
                                              _detailBadge(
                                                '$bagsPerCarton كيس/كرتونة',
                                                Colors.indigo,
                                              ),
                                              _detailBadge(
                                                '$totalBags كيس إجمالاً',
                                                Colors.purple,
                                              ),
                                            ],
                                            if (totalKg > 0)
                                              _detailBadge(
                                                '${totalKg.toStringAsFixed(0)} كجم',
                                                Colors.teal,
                                              ),
                                            _detailBadge(
                                              '${formatCurrency(unitPrice)} / ${_unitLabel(item.unitType)}',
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
                            // Total footer
                            Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 12,
                                vertical: 8,
                              ),
                              decoration: BoxDecoration(
                                color: AppColors.coffee.withAlpha(
                                  isDark ? 30 : 15,
                                ),
                                borderRadius: const BorderRadius.vertical(
                                  bottom: Radius.circular(8),
                                ),
                                border: Border.all(
                                  color: AppColors.coffee.withAlpha(60),
                                ),
                              ),
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.stretch,
                                children: [
                                  if (order.discountAmount > 0) ...[
                                    Row(
                                      children: [
                                        Expanded(
                                          child: Text(
                                            'خصم${order.discountType == 'percent' ? ' (%)' : ''}',
                                            style: const TextStyle(
                                              fontSize: 12,
                                              color: Colors.orange,
                                            ),
                                          ),
                                        ),
                                        Text(
                                          '− ${formatCurrency(order.discountAmount)}',
                                          style: const TextStyle(
                                            fontSize: 12,
                                            color: Colors.orange,
                                            fontWeight: FontWeight.bold,
                                          ),
                                        ),
                                      ],
                                    ),
                                    const SizedBox(height: 4),
                                  ],
                                  Row(
                                    children: [
                                      Expanded(
                                        child: Text(
                                          'الإجمالي الكلي',
                                          style: TextStyle(
                                            fontSize: 13,
                                            fontWeight: FontWeight.bold,
                                            color: neo.text,
                                          ),
                                        ),
                                      ),
                                      Text(
                                        formatCurrency(order.totalAmount),
                                        style: const TextStyle(
                                          fontSize: 14,
                                          fontWeight: FontWeight.bold,
                                          color: AppColors.coffee,
                                        ),
                                      ),
                                    ],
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
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _chip(String label, String value, Color color, NeoTheme neo) =>
      Container(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 5),
        decoration: BoxDecoration(
          color: color.withAlpha(20),
          borderRadius: BorderRadius.circular(8),
          border: Border.all(color: color.withAlpha(60)),
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(label, style: TextStyle(fontSize: 10, color: neo.textSub)),
            Text(
              value,
              style: TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.bold,
                color: color,
              ),
            ),
          ],
        ),
      );

  String _unitLabel(String unitType) => switch (unitType) {
    'carton' => 'كرتونة',
    'kilo' => 'كجم',
    _ => 'كيس',
  };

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
}
