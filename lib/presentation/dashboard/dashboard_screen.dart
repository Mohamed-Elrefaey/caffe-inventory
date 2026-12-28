import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/neo_theme.dart';
import '../../core/app_colors.dart';
import '../../core/providers.dart';
import '../../core/utils.dart';
import '../shared/widgets.dart';

class DashboardScreen extends ConsumerWidget {
  const DashboardScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final statsAsync = ref.watch(dashboardStatsProvider);
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final neo = NeoTheme(isDark);

    return AppScreenLayout(
      title: 'لوحة التحكم',
      neo: neo,
      actions: [
        AppHeaderButton(
          label: 'مسح البيانات',
          icon: Icons.delete_sweep,
          neo: neo,
          color: AppColors.danger,
          onTap: () => _confirmClear(context, ref, neo),
        ),
      ],
      body: statsAsync.when(
        loading: () => const Padding(
          padding: EdgeInsets.all(60),
          child: Center(child: AppLoading()),
        ),
        error: (e, _) => Center(child: Text('خطأ: $e')),
        data: (stats) {
          final margin = stats.totalSales > 0
              ? stats.realizedProfit / stats.totalSales * 100
              : 0.0;

          return SingleChildScrollView(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                // ── Financial ────────────────────────────────────────────
                NeoSectionLabel(
                  text: 'الملخص المالي',
                  icon: Icons.bar_chart,
                  neo: neo,
                ),
                const SizedBox(height: 10),
                _DashGrid(
                  neo: neo,
                  cards: [
                    _CardData(
                      'إجمالي المبيعات',
                      formatCurrency(stats.totalSales),
                      Icons.trending_up,
                      AppColors.success,
                    ),
                    _CardData(
                      'إجمالي المدفوعات',
                      formatCurrency(stats.totalPayments),
                      Icons.payments,
                      AppColors.info,
                    ),
                    _CardData(
                      'الأرصدة المستحقة',
                      formatCurrency(stats.outstanding),
                      Icons.account_balance_wallet,
                      stats.outstanding > 0
                          ? AppColors.danger
                          : AppColors.success,
                    ),
                    _CardData(
                      'الربح التقديري\n(المخزن الحالي)',
                      formatCurrency(stats.estimatedProfit),
                      Icons.monetization_on,
                      stats.estimatedProfit >= 0
                          ? const Color(0xFF00897B)
                          : AppColors.danger,
                    ),
                  ],
                ),

                const SizedBox(height: 18),
                NeoSectionLabel(
                  text: 'نظرة عامة',
                  icon: Icons.dashboard,
                  neo: neo,
                ),
                const SizedBox(height: 10),
                _DashGrid(
                  neo: neo,
                  cards: [
                    _CardData(
                      'المنتجات',
                      '${stats.productCount}',
                      Icons.coffee,
                      const Color(0xFF6D4C41),
                    ),
                    _CardData(
                      'العملاء',
                      '${stats.customerCount}',
                      Icons.people,
                      const Color(0xFF5E35B1),
                    ),
                    _CardData(
                      'الطلبات',
                      '${stats.orderCount}',
                      Icons.receipt_long,
                      AppColors.warning,
                    ),
                    _CardData(
                      'المخزون',
                      '${stats.totalStock} وحدة',
                      Icons.inventory_2,
                      stats.totalStock > 0
                          ? AppColors.success
                          : AppColors.danger,
                    ),
                    _CardData(
                      'الربح المحقق\n(مبيعات فعلية)',
                      formatCurrency(stats.realizedProfit),
                      Icons.trending_up,
                      stats.realizedProfit >= 0
                          ? AppColors.success
                          : AppColors.danger,
                    ),
                    _CardData(
                      'هامش الربح\n(على المباع)',
                      '${margin.toStringAsFixed(1)}%',
                      Icons.pie_chart,
                      const Color(0xFF8E24AA),
                    ),
                  ],
                ),

                const SizedBox(height: 22),
                NeoSectionLabel(
                  text: 'الأرصدة المستحقة',
                  icon: Icons.warning_amber,
                  neo: neo,
                  color: AppColors.warning,
                ),
                const SizedBox(height: 10),
                NeoBox(
                  neo: neo,
                  padding: const EdgeInsets.all(14),
                  child: stats.debtors.isEmpty
                      ? Row(
                          children: [
                            NeoIconBadge(
                              icon: Icons.check_circle,
                              color: AppColors.success,
                              neo: neo,
                              size: 36,
                            ),
                            const SizedBox(width: 10),
                            const Text(
                              'لا يوجد أرصدة مستحقة!',
                              style: TextStyle(
                                fontWeight: FontWeight.bold,
                                color: AppColors.success,
                                fontSize: 14,
                              ),
                            ),
                          ],
                        )
                      : Column(
                          children: stats.debtors
                              .map(
                                (c) => Padding(
                                  padding: const EdgeInsets.symmetric(
                                    vertical: 5,
                                  ),
                                  child: Row(
                                    children: [
                                      Icon(
                                        Icons.person_outline,
                                        color: neo.textSub,
                                        size: 18,
                                      ),
                                      const SizedBox(width: 8),
                                      Expanded(
                                        child: Text(
                                          c.name,
                                          style: TextStyle(
                                            fontWeight: FontWeight.bold,
                                            color: neo.text,
                                            fontSize: 13,
                                          ),
                                        ),
                                      ),
                                      NeoBox(
                                        neo: neo,
                                        inset: true,
                                        padding: const EdgeInsets.symmetric(
                                          horizontal: 12,
                                          vertical: 5,
                                        ),
                                        radius: 10,
                                        child: Text(
                                          formatCurrency(c.balance),
                                          style: const TextStyle(
                                            color: AppColors.danger,
                                            fontWeight: FontWeight.bold,
                                            fontSize: 12,
                                          ),
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              )
                              .toList(),
                        ),
                ),
              ],
            ),
          );
        },
      ),
    );
  }

  Future<void> _confirmClear(
    BuildContext context,
    WidgetRef ref,
    NeoTheme neo,
  ) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Row(
          children: [
            Icon(Icons.warning_amber_rounded, color: Colors.orange),
            SizedBox(width: 8),
            Text('مسح البيانات', style: TextStyle(color: Colors.orange)),
          ],
        ),
        content: const Text(
          'سيتم حذف جميع البيانات نهائياً:\n'
          '• المنتجات\n'
          '• الدفعات والمخزون\n'
          '• العملاء\n'
          '• أوامر البيع والمدفوعات\n\n'
          'هذا الإجراء لا يمكن التراجع عنه!',
          style: TextStyle(fontSize: 14),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('إلغاء'),
          ),
          ElevatedButton.icon(
            icon: const Icon(Icons.delete_sweep),
            label: const Text('مسح'),
            style: ElevatedButton.styleFrom(
              backgroundColor: Colors.orange,
              foregroundColor: Colors.white,
            ),
            onPressed: () => Navigator.pop(ctx, true),
          ),
        ],
      ),
    );
    if (confirmed == true && context.mounted) {
      await ref.read(databaseProvider).clearAllData();
      if (context.mounted) context.showSuccess('تم مسح جميع البيانات ✓');
    }
  }
}

// ── Sub-widgets ──────────────────────────────────────────────────────────────

class _DashGrid extends StatelessWidget {
  final NeoTheme neo;
  final List<_CardData> cards;
  const _DashGrid({required this.neo, required this.cards});

  @override
  Widget build(BuildContext context) {
    return Wrap(
      spacing: 12,
      runSpacing: 12,
      children: cards.map((c) => _MiniCard(data: c, neo: neo)).toList(),
    );
  }
}

class _CardData {
  final String title, value;
  final IconData icon;
  final Color color;
  const _CardData(this.title, this.value, this.icon, this.color);
}

class _MiniCard extends StatelessWidget {
  final _CardData data;
  final NeoTheme neo;
  const _MiniCard({required this.data, required this.neo});

  @override
  Widget build(BuildContext context) {
    final w = (MediaQuery.of(context).size.width - 76 - 32 - 36) / 4;
    return SizedBox(
      width: w.clamp(150.0, 260.0),
      child: NeoBox(
        neo: neo,
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          children: [
            Row(
              children: [
                NeoIconBadge(
                  icon: data.icon,
                  color: data.color,
                  neo: neo,
                  size: 36,
                ),
                const Spacer(),
                Container(
                  width: 5,
                  height: 5,
                  decoration: BoxDecoration(
                    color: data.color,
                    shape: BoxShape.circle,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 10),
            Text(
              data.title,
              style: TextStyle(
                color: neo.textSub,
                fontSize: 11,
                fontWeight: FontWeight.w500,
              ),
            ),
            const SizedBox(height: 4),
            Text(
              data.value,
              style: TextStyle(
                color: data.color,
                fontSize: 15,
                fontWeight: FontWeight.bold,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
