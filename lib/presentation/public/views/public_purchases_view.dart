/// Public Purchases View — المخزن (جميع المنتجات + كمياتها دائماً)
library;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/app_colors.dart';
import '../../../core/neo_theme.dart';
import '../../../core/providers.dart' show triggerPublicRefresh;
import '../../../core/utils.dart';
import '../../../data/database/app_database.dart';
import '../../purchases/purchases_screen.dart';
import '../../products/products_provider.dart';
import '../../purchases/batches_provider.dart';
import '../../shared/widgets.dart';

class PublicPurchasesView extends ConsumerWidget {
  const PublicPurchasesView({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final productsAsync = ref.watch(productsProvider);
    final batchesAsync = ref.watch(batchesProvider);
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final neo = NeoTheme(isDark);

    return AppScreenLayout(
      title: 'المخزن',
      neo: neo,
      countLabel: productsAsync.maybeWhen(
        data: (p) => '${p.length} منتج',
        orElse: () => null,
      ),
      floatingActionButton: _PubPurchaseFab(
        neo: neo,
        onTap: () async {
          await PurchasesScreen.showEntryOrderDialog(context, ref);
          if (context.mounted) triggerPublicRefresh(ref);
        },
      ),
      body: productsAsync.when(
        loading: () => const AppLoading(),
        error: (e, _) => Center(child: Text('خطأ: $e')),
        data: (products) {
          if (products.isEmpty) {
            return AppEmptyState(
              icon: Icons.inventory_2_outlined,
              title: 'لا توجد منتجات بعد',
              neo: neo,
            );
          }
          return batchesAsync.when(
            loading: () => const AppLoading(),
            error: (e, _) => Center(child: Text('خطأ: $e')),
            data: (allBatches) {
              // إجماليات سريعة
              final totalRemaining = allBatches.fold<double>(
                0,
                (s, b) => s + b.quantityRemaining,
              );
              final outOfStock = products.where((p) {
                final rem = allBatches
                    .where((b) => b.productId == p.id)
                    .fold<double>(0, (s, b) => s + b.quantityRemaining);
                return rem <= 0;
              }).length;

              return ListView(
                padding: const EdgeInsets.fromLTRB(16, 16, 16, 100),
                children: [
                  // ── ملخص سريع ─────────────────────────────────────────
                  _SummaryBar(
                    neo: neo,
                    totalProducts: products.length,
                    totalBags: totalRemaining.toInt(),
                    outOfStock: outOfStock,
                  ),
                  const SizedBox(height: 16),
                  // ── بطاقة مستقلة لكل (منتج + نسبة + وزن الكيس) ──────────────
                  for (final p in products) ...[
                    ...() {
                      final pBatches = allBatches
                          .where((b) => b.productId == p.id)
                          .toList();
                      final keyMap = <String, List<Batche>>{};
                      for (final b in pBatches) {
                        keyMap
                            .putIfAbsent(
                              '${b.blendRatio}||${b.weightPerBag}',
                              () => [],
                            )
                            .add(b);
                      }
                      if (keyMap.isEmpty) keyMap[''] = [];
                      final sortedKeys = keyMap.keys.toList()..sort();
                      return sortedKeys.map((k) {
                        final rBatches = keyMap[k]!;
                        final remaining = rBatches.fold<double>(
                          0,
                          (s, b) => s + b.quantityRemaining,
                        );
                        final received = rBatches.fold<double>(
                          0,
                          (s, b) => s + b.quantityReceived,
                        );
                        final active =
                            rBatches
                                .where((b) => b.quantityRemaining > 0)
                                .toList()
                              ..sort(
                                (a, b) => a.entryDate.compareTo(b.entryDate),
                              );
                        final fifo = active.isNotEmpty ? active.first : null;
                        final sorted = [...rBatches]
                          ..sort((a, b) => b.entryDate.compareTo(a.entryDate));
                        final last = sorted.isNotEmpty ? sorted.first : null;
                        final ratio = last?.blendRatio ?? '';
                        double? profitPct;
                        if (last != null &&
                            last.bagsPerCarton > 0 &&
                            last.bagSalePrice > 0) {
                          final bagCost =
                              last.cartonPurchasePrice / last.bagsPerCarton;
                          profitPct =
                              (last.bagSalePrice - bagCost) /
                              last.bagSalePrice *
                              100;
                        }
                        return _StockCard(
                          product: p,
                          blendRatio: ratio,
                          remaining: remaining,
                          received: received,
                          batchCount: rBatches.length,
                          nextPrice: last?.bagSalePrice,
                          nextCartonPrice: last?.cartonSalePrice,
                          profitPct: profitPct,
                          weightPerBag:
                              fifo?.weightPerBag ?? last?.weightPerBag ?? 0,
                          bagsPerCarton:
                              fifo?.bagsPerCarton ?? last?.bagsPerCarton ?? 0,
                          neo: neo,
                          isDark: isDark,
                        );
                      });
                    }(),
                  ],
                ],
              );
            },
          );
        },
      ),
    );
  }
}

// ─── Summary bar ─────────────────────────────────────────────────────────────

class _SummaryBar extends StatelessWidget {
  final NeoTheme neo;
  final int totalProducts, totalBags, outOfStock;
  const _SummaryBar({
    required this.neo,
    required this.totalProducts,
    required this.totalBags,
    required this.outOfStock,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
      decoration: BoxDecoration(
        color: neo.bg,
        borderRadius: BorderRadius.circular(16),
        boxShadow: neo.raisedShadow,
      ),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceAround,
        children: [
          _SumItem(
            label: 'منتجات',
            value: '$totalProducts',
            icon: Icons.coffee,
            color: AppColors.coffee,
            neo: neo,
          ),
          _Divider(neo: neo),
          _SumItem(
            label: 'إجمالي المخزون',
            value: '$totalBags وحدة',
            icon: Icons.inventory_2,
            color: AppColors.success,
            neo: neo,
          ),
          _Divider(neo: neo),
          _SumItem(
            label: 'نفد المخزون',
            value: '$outOfStock',
            icon: Icons.warning_amber,
            color: outOfStock > 0 ? AppColors.danger : AppColors.success,
            neo: neo,
          ),
        ],
      ),
    );
  }
}

class _Divider extends StatelessWidget {
  final NeoTheme neo;
  const _Divider({required this.neo});
  @override
  Widget build(BuildContext context) =>
      Container(width: 1, height: 36, color: neo.divider);
}

class _SumItem extends StatelessWidget {
  final String label, value;
  final IconData icon;
  final Color color;
  final NeoTheme neo;
  const _SumItem({
    required this.label,
    required this.value,
    required this.icon,
    required this.color,
    required this.neo,
  });

  @override
  Widget build(BuildContext context) => Column(
    mainAxisSize: MainAxisSize.min,
    children: [
      Icon(icon, color: color, size: 20),
      const SizedBox(height: 4),
      Text(
        value,
        style: TextStyle(
          fontWeight: FontWeight.bold,
          fontSize: 14,
          color: neo.text,
        ),
      ),
      Text(label, style: TextStyle(fontSize: 10, color: neo.textSub)),
    ],
  );
}

// ─── Stock Card ───────────────────────────────────────────────────────────────

class _StockCard extends StatelessWidget {
  final Product product;
  final String blendRatio;
  final double remaining, received;
  final int batchCount;
  final double? nextPrice;
  final double? nextCartonPrice;
  final double? profitPct;
  final double weightPerBag;
  final int bagsPerCarton;
  final NeoTheme neo;
  final bool isDark;

  const _StockCard({
    required this.product,
    required this.blendRatio,
    required this.remaining,
    required this.received,
    required this.batchCount,
    required this.neo,
    required this.isDark,
    this.nextPrice,
    this.nextCartonPrice,
    this.profitPct,
    this.weightPerBag = 0,
    this.bagsPerCarton = 0,
  });

  @override
  Widget build(BuildContext context) {
    final inStock = remaining > 0;
    final pct = received > 0 ? (remaining / received).clamp(0.0, 1.0) : 0.0;
    final stockColor = inStock
        ? (pct > 0.3 ? AppColors.success : AppColors.warning)
        : AppColors.danger;
    final totalKg = weightPerBag > 0 ? remaining * weightPerBag : 0.0;
    final totalCartons = bagsPerCarton > 0 ? remaining / bagsPerCarton : 0.0;

    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Container(
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: neo.bg,
          borderRadius: BorderRadius.circular(16),
          boxShadow: neo.raisedShadow,
          border: Border.all(
            color: inStock
                ? Colors.transparent
                : AppColors.danger.withAlpha(80),
            width: 1.2,
          ),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // ── Row 1: اسم + أيقونة ──────────────────────────────────────
            Row(
              children: [
                Container(
                  width: 44,
                  height: 44,
                  decoration: BoxDecoration(
                    color: stockColor.withAlpha(isDark ? 40 : 25),
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Icon(
                    inStock ? Icons.inventory_2 : Icons.inventory_2_outlined,
                    color: stockColor,
                    size: 22,
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        product.category,
                        style: TextStyle(
                          fontWeight: FontWeight.bold,
                          fontSize: 16,
                          color: neo.text,
                        ),
                      ),
                      const SizedBox(height: 3),
                      Wrap(
                        spacing: 6,
                        runSpacing: 4,
                        crossAxisAlignment: WrapCrossAlignment.center,
                        children: [
                          if (product.type.isNotEmpty)
                            Text(
                              product.type,
                              style: TextStyle(
                                fontSize: 13,
                                fontWeight: FontWeight.w600,
                                color: neo.text,
                              ),
                            ),
                          if (blendRatio.isNotEmpty)
                            Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 8,
                                vertical: 3,
                              ),
                              decoration: BoxDecoration(
                                color: AppColors.coffee.withAlpha(
                                  isDark ? 60 : 35,
                                ),
                                borderRadius: BorderRadius.circular(6),
                                border: Border.all(
                                  color: AppColors.coffee.withAlpha(90),
                                ),
                              ),
                              child: Text(
                                'نسبة: $blendRatio',
                                style: const TextStyle(
                                  fontSize: 12,
                                  fontWeight: FontWeight.bold,
                                  color: AppColors.coffee,
                                ),
                              ),
                            ),
                          if (weightPerBag > 0)
                            Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 8,
                                vertical: 3,
                              ),
                              decoration: BoxDecoration(
                                color: AppColors.info.withAlpha(
                                  isDark ? 60 : 35,
                                ),
                                borderRadius: BorderRadius.circular(6),
                                border: Border.all(
                                  color: AppColors.info.withAlpha(90),
                                ),
                              ),
                              child: Text(
                                product.type == 'كبسولات'
                                    ? '${fmtQty(weightPerBag)} كبسولة/صغيرة'
                                    : 'وزن الكيس: ${fmtQty(weightPerBag)} كجم',
                                style: const TextStyle(
                                  fontSize: 12,
                                  fontWeight: FontWeight.bold,
                                  color: AppColors.info,
                                ),
                              ),
                            ),
                        ],
                      ),
                    ],
                  ),
                ),
                // بادج الحالة
                AppStatusChip(
                  label: inStock ? 'متوفر' : 'نفد',
                  color: stockColor,
                  neo: neo,
                ),
              ],
            ),

            const SizedBox(height: 14),

            // ── Row 2: الكمية + شريط ─────────────────────────────────────
            Row(
              children: [
                Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      fmtQty(remaining),
                      style: TextStyle(
                        fontSize: 28,
                        fontWeight: FontWeight.bold,
                        color: stockColor,
                      ),
                    ),
                    Text(
                      'كيس/وحدة',
                      style: TextStyle(fontSize: 11, color: neo.textSub),
                    ),
                    const SizedBox(height: 4),
                    if (totalCartons > 0)
                      Text(
                        '${fmtQty(totalCartons)} كرتونة',
                        style: TextStyle(
                          fontSize: 13,
                          fontWeight: FontWeight.w600,
                          color: neo.text,
                        ),
                      ),
                    if (totalKg > 0)
                      Text(
                        '${totalKg.toStringAsFixed(1)} كجم',
                        style: TextStyle(fontSize: 12, color: neo.textSub),
                      ),
                  ],
                ),
                const SizedBox(width: 20),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      ClipRRect(
                        borderRadius: BorderRadius.circular(4),
                        child: LinearProgressIndicator(
                          value: pct,
                          minHeight: 6,
                          backgroundColor: neo.divider,
                          valueColor: AlwaysStoppedAnimation(stockColor),
                        ),
                      ),
                      const SizedBox(height: 6),
                      Wrap(
                        spacing: 6,
                        runSpacing: 4,
                        children: [
                          _InfoChip(
                            label: 'مستلم',
                            value: fmtQty(received),
                            neo: neo,
                          ),
                          _InfoChip(
                            label: 'دفعات',
                            value: '$batchCount',
                            neo: neo,
                          ),
                          if (nextPrice != null)
                            _InfoChip(
                              label: 'بيع/كيس',
                              value: formatCurrency(nextPrice!),
                              neo: neo,
                              color: AppColors.info,
                            ),
                          if (nextCartonPrice != null && nextCartonPrice! > 0)
                            _InfoChip(
                              label: 'بيع/كرتونة',
                              value: formatCurrency(nextCartonPrice!),
                              neo: neo,
                              color: AppColors.warning,
                            ),
                        ],
                      ),
                    ],
                  ),
                ),
              ],
            ),

            if (!inStock)
              const Padding(
                padding: EdgeInsets.only(top: 10),
                child: Row(
                  children: [
                    Icon(
                      Icons.warning_amber,
                      size: 14,
                      color: AppColors.danger,
                    ),
                    SizedBox(width: 4),
                    Text(
                      'نفد المخزون',
                      style: TextStyle(fontSize: 11, color: AppColors.danger),
                    ),
                  ],
                ),
              ),
          ],
        ),
      ),
    );
  }
}

class _InfoChip extends StatelessWidget {
  final String label, value;
  final NeoTheme neo;
  final Color? color;
  const _InfoChip({
    required this.label,
    required this.value,
    required this.neo,
    this.color,
  });

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
    decoration: BoxDecoration(
      color: (color ?? neo.textSub).withAlpha(20),
      borderRadius: BorderRadius.circular(6),
    ),
    child: RichText(
      text: TextSpan(
        children: [
          TextSpan(
            text: '$label: ',
            style: TextStyle(fontSize: 10, color: neo.textSub),
          ),
          TextSpan(
            text: value,
            style: TextStyle(
              fontSize: 11,
              fontWeight: FontWeight.bold,
              color: color ?? neo.text,
            ),
          ),
        ],
      ),
    ),
  );
}

// ─── FAB ─────────────────────────────────────────────────────────────────────

class _PubPurchaseFab extends StatelessWidget {
  final NeoTheme neo;
  final VoidCallback onTap;
  const _PubPurchaseFab({required this.neo, required this.onTap});

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 14),
        decoration: BoxDecoration(
          color: AppColors.coffee,
          borderRadius: BorderRadius.circular(18),
          boxShadow: [
            BoxShadow(
              color: AppColors.coffee.withAlpha(100),
              blurRadius: 16,
              offset: const Offset(0, 6),
            ),
            BoxShadow(
              color: Colors.black.withAlpha(40),
              blurRadius: 8,
              offset: const Offset(0, 3),
            ),
          ],
        ),
        child: const Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(Icons.add_shopping_cart, color: Colors.white, size: 22),
            SizedBox(width: 8),
            Text(
              'إنشاء أمر شراء',
              style: TextStyle(
                color: Colors.white,
                fontWeight: FontWeight.bold,
                fontSize: 14,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
