import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/neo_theme.dart';
import '../../core/app_colors.dart';
import '../../core/utils.dart';
import '../../data/database/app_database.dart';
import '../shared/widgets.dart';
import '../products/products_provider.dart';
import '../purchases/batches_provider.dart';

class StockScreen extends ConsumerWidget {
  const StockScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final productsAsync = ref.watch(productsProvider);
    final batchesAsync = ref.watch(batchesProvider);
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final neo = NeoTheme(isDark);

    return AppScreenLayout(
      title: 'المخزون',
      neo: neo,
      body: productsAsync.when(
        loading: () => const AppLoading(),
        error: (e, _) => Center(child: Text('خطأ: $e')),
        data: (products) {
          if (products.isEmpty) {
            return AppEmptyState(
              icon: Icons.inventory_2_outlined,
              title: 'لا توجد منتجات',
              neo: neo,
            );
          }
          return batchesAsync.when(
            loading: () => const AppLoading(),
            error: (e, _) => Center(child: Text('خطأ: $e')),
            data: (allBatches) {
              final groups = _buildStockGroups(products, allBatches);

              // Grand totals
              double grandBags = 0, grandSold = 0, grandKg = 0, grandSoldKg = 0;
              for (final g in groups) {
                grandBags += g.totalBags;
                grandSold += g.totalSoldBags;
                grandKg += g.totalKg;
                grandSoldKg += g.totalSoldKg;
              }

              return Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    // Summary bar
                    Container(
                      padding: const EdgeInsets.all(16),
                      decoration: neo.raisedBox(),
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.spaceAround,
                        children: [
                          _SummaryItem(
                            label: 'إجمالي المخزون',
                            value: '${fmtQty(grandBags)} وحدة',
                            icon: Icons.inventory,
                            neo: neo,
                          ),
                          _SummaryItem(
                            label: 'بالكيلو',
                            value: '${grandKg.toStringAsFixed(1)} كجم',
                            icon: Icons.scale,
                            neo: neo,
                          ),
                          _SummaryItem(
                            label: 'إجمالي المباع',
                            value: '${fmtQty(grandSold)} وحدة',
                            icon: Icons.sell,
                            neo: neo,
                          ),
                          _SummaryItem(
                            label: 'المباع بالكيلو',
                            value: '${grandSoldKg.toStringAsFixed(1)} كجم',
                            icon: Icons.local_shipping,
                            neo: neo,
                          ),
                          _SummaryItem(
                            label: 'أصناف',
                            value: '${groups.length}',
                            icon: Icons.category,
                            neo: neo,
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 16),
                    Expanded(
                      child: AppDataTable(
                        neo: neo,
                        scrollVertical: true,
                        columns: [
                          cCol('#'),
                          cCol('الصنف'),
                          cCol('النوع'),
                          cCol('النسبة'),
                          cCol('المخزون (وحدة)'),
                          cCol('الوحدة/الحاوية'),
                          cCol('الوزن/التفاصيل'),
                          cCol('الإجمالي (كجم)'),
                          cCol('مباع (وحدة)'),
                          cCol('مباع (كجم)'),
                          cCol('دفعات نشطة'),
                          cCol('سعر بيع (FIFO)'),
                          cCol('الحالة'),
                        ],
                        rows: groups.asMap().entries.map((entry) {
                          final i = entry.key;
                          final g = entry.value;

                          final String unitPerContainer,
                              weightDetail,
                              totalKgStr,
                              soldKgStr,
                              salePriceLabel;
                          if (g.type == 'كبسولات') {
                            unitPerContainer = '${g.bagsPerCarton} صغيرة/كبيرة';
                            weightDetail =
                                '${fmtQty(g.weightPerBag)} كبسولة/صغيرة';
                            totalKgStr = '-';
                            soldKgStr = '-';
                            salePriceLabel = g.nextBatchPrice ?? '-';
                          } else {
                            unitPerContainer = '${g.bagsPerCarton} كيس/كرتونة';
                            weightDetail = '${fmtQty(g.weightPerBag)} كجم/كيس';
                            totalKgStr = '${g.totalKg.toStringAsFixed(1)} كجم';
                            soldKgStr =
                                '${g.totalSoldKg.toStringAsFixed(1)} كجم';
                            salePriceLabel = g.nextBatchPrice ?? '-';
                          }

                          return DataRow(
                            cells: [
                              cCellText('${i + 1}'),
                              cCellText(
                                g.category,
                                style: const TextStyle(
                                  fontWeight: FontWeight.bold,
                                ),
                              ),
                              cCell(ProductTypeChip(type: g.type, neo: neo)),
                              cCellText(
                                g.blendRatio.isEmpty ? '-' : g.blendRatio,
                                style: TextStyle(
                                  fontWeight: FontWeight.bold,
                                  color: neo.isDark
                                      ? Colors.indigo.shade300
                                      : Colors.indigo.shade700,
                                ),
                              ),
                              cCell(
                                AppStatusChip(
                                  label: '${fmtQty(g.totalBags)} ${g.unit}',
                                  color: g.totalBags > 0
                                      ? Colors.green
                                      : Colors.red,
                                  neo: neo,
                                ),
                              ),
                              cCellText(unitPerContainer),
                              cCellText(weightDetail),
                              cCellText(
                                totalKgStr,
                                style: TextStyle(
                                  fontWeight: FontWeight.bold,
                                  color: g.totalKg > 0
                                      ? (neo.isDark
                                            ? Colors.greenAccent.shade200
                                            : Colors.green.shade800)
                                      : (neo.isDark
                                            ? Colors.redAccent.shade100
                                            : Colors.red.shade800),
                                ),
                              ),
                              cCellText(
                                '${fmtQty(g.totalSoldBags)} ${g.unit}',
                                style: TextStyle(
                                  color: Colors.orange.shade300,
                                  fontWeight: FontWeight.bold,
                                ),
                              ),
                              cCellText(
                                soldKgStr,
                                style: TextStyle(color: Colors.orange.shade300),
                              ),
                              cCellText('${g.activeBatchCount}'),
                              cCellText(salePriceLabel),
                              cCell(
                                StockStatusChip(qty: g.totalBags, neo: neo),
                              ),
                            ],
                          );
                        }).toList(),
                      ),
                    ),
                  ],
                ),
              );
            },
          );
        },
      ),
    );
  }

  /// بناء مجموعات المخزون بشكل متزامن من قوائم المنتجات والدفعات المحمّلة مسبقاً
  List<_StockGroup> _buildStockGroups(
    List<Product> products,
    List<Batche> allBatches,
  ) {
    final groups = <_StockGroup>[];
    for (final p in products) {
      final productBatches = allBatches
          .where((b) => b.productId == p.id)
          .toList();
      final map = <String, List<Batche>>{};
      for (final b in productBatches) {
        map
            .putIfAbsent(
              '${normalizeBlendRatio(b.blendRatio)}||${b.weightPerBag}',
              () => [],
            )
            .add(b);
      }
      for (final entry in map.entries) {
        final batches = entry.value;
        final blendRatio = batches.first.blendRatio;
        final weightPerBag = batches.first.weightPerBag;
        final bagsPerCarton = batches.first.bagsPerCarton;
        final totalBags = batches.fold<double>(
          0,
          (s, b) => s + b.quantityRemaining,
        );
        final totalSold = batches.fold<double>(
          0,
          (s, b) => s + (b.quantityReceived - b.quantityRemaining),
        );
        final totalKg = totalBags * weightPerBag;
        final totalSoldKg = totalSold * weightPerBag;
        final active = batches.where((b) => b.quantityRemaining > 0).toList()
          ..sort((a, b) => a.entryDate.compareTo(b.entryDate));

        groups.add(
          _StockGroup(
            category: p.category,
            type: p.type,
            unit: unitLabel(p.type),
            blendRatio: blendRatio,
            weightPerBag: weightPerBag,
            bagsPerCarton: bagsPerCarton,
            totalBags: totalBags,
            totalKg: totalKg,
            totalCartons: bagsPerCarton > 0 ? totalBags / bagsPerCarton : 0.0,
            totalSoldBags: totalSold,
            totalSoldKg: totalSoldKg,
            activeBatchCount: active.length,
            nextBatchPrice: active.isNotEmpty
                ? formatCurrency(active.first.bagSalePrice)
                : null,
          ),
        );
      }
    }
    return groups;
  }
}

// ── Sub-widgets ──────────────────────────────────────────────────────────────

class _SummaryItem extends StatelessWidget {
  final String label, value;
  final IconData icon;
  final NeoTheme neo;
  const _SummaryItem({
    required this.label,
    required this.value,
    required this.icon,
    required this.neo,
  });

  @override
  Widget build(BuildContext context) => Column(
    children: [
      Icon(icon, size: 26, color: AppColors.coffee),
      const SizedBox(height: 4),
      Text(
        value,
        style: TextStyle(
          fontSize: 16,
          fontWeight: FontWeight.bold,
          color: neo.text,
        ),
      ),
      Text(label, style: TextStyle(fontSize: 11, color: neo.textSub)),
    ],
  );
}

// ── Data model ───────────────────────────────────────────────────────────────

class _StockGroup {
  final String category, type, unit, blendRatio;
  final double weightPerBag,
      totalBags,
      totalKg,
      totalCartons,
      totalSoldBags,
      totalSoldKg;
  final int bagsPerCarton, activeBatchCount;
  final String? nextBatchPrice;

  const _StockGroup({
    required this.category,
    required this.type,
    required this.unit,
    required this.blendRatio,
    required this.weightPerBag,
    required this.bagsPerCarton,
    required this.totalBags,
    required this.totalKg,
    required this.totalCartons,
    required this.totalSoldBags,
    required this.totalSoldKg,
    required this.activeBatchCount,
    this.nextBatchPrice,
  });
}
