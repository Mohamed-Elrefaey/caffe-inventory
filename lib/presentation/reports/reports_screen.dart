/// MVVM — View for Reports (الجرد والتقارير)
///
/// State is kept in [_ReportsScreenState] (a ViewModel-lite pattern since
/// this screen has complex local UI state). DB calls go through [databaseProvider].
library;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/app_colors.dart';
import '../../core/neo_theme.dart';
import '../../core/providers.dart';
import '../../core/utils.dart';
import '../../data/database/app_database.dart';
import '../shared/widgets.dart';

enum ReportPeriod { monthly, quarterly, semiAnnual, annual, custom }

class ReportsScreen extends ConsumerStatefulWidget {
  const ReportsScreen({super.key});

  @override
  ConsumerState<ReportsScreen> createState() => _ReportsScreenState();
}

class _ReportsScreenState extends ConsumerState<ReportsScreen> {
  ReportPeriod _period = ReportPeriod.monthly;
  DateTime _fromDate = DateTime(DateTime.now().year, DateTime.now().month, 1);
  DateTime _toDate = DateTime.now();
  bool _loaded = false;

  // ── Report data ─────────────────────────────────────────────────────────────
  double _totalSales = 0;
  double _totalPayments = 0;
  double _purchaseCost = 0;
  int _orderCount = 0;
  double _bagsSold = 0;
  double _bagsReceived = 0;

  List<
    ({
      String productId,
      String category,
      String type,
      double qtySold,
      double revenue,
    })
  >
  _productSales = [];
  List<
    ({
      String customerId,
      String name,
      int orderCount,
      double totalAmount,
      double totalPaid,
    })
  >
  _customerSales = [];
  List<Batche> _periodBatches = [];

  // ── Lifecycle ────────────────────────────────────────────────────────────────

  @override
  void initState() {
    super.initState();
    _updateDatesForPeriod();
  }

  @override
  Widget build(BuildContext context) {
    // ── Auto-refresh: reload whenever ANY table changes ────────────────────
    ref.listen(dashboardStatsProvider, (_, _) {
      if (mounted) _loadReport();
    });
    return _buildContent(context);
  }

  // ── Private methods ──────────────────────────────────────────────────────────

  void _updateDatesForPeriod() {
    final now = DateTime.now();
    switch (_period) {
      case ReportPeriod.monthly:
        _fromDate = DateTime(now.year, now.month, 1);
        _toDate = DateTime(now.year, now.month + 1, 0, 23, 59, 59);
      case ReportPeriod.quarterly:
        final qStart = ((now.month - 1) ~/ 3) * 3 + 1;
        _fromDate = DateTime(now.year, qStart, 1);
        _toDate = DateTime(now.year, qStart + 3, 0, 23, 59, 59);
      case ReportPeriod.semiAnnual:
        final hStart = now.month <= 6 ? 1 : 7;
        _fromDate = DateTime(now.year, hStart, 1);
        _toDate = DateTime(now.year, hStart + 6, 0, 23, 59, 59);
      case ReportPeriod.annual:
        _fromDate = DateTime(now.year, 1, 1);
        _toDate = DateTime(now.year, 12, 31, 23, 59, 59);
      case ReportPeriod.custom:
        break; // keep existing dates
    }
    _loadReport();
  }

  Future<void> _loadReport() async {
    final db = ref.read(databaseProvider);
    final from = _fromDate.millisecondsSinceEpoch;
    final to = _toDate.millisecondsSinceEpoch;

    final results = await Future.wait([
      db.getSalesAmountBetween(from, to),
      db.getPaymentsReceivedBetween(from, to),
      db.getPurchaseCostBetween(from, to),
      db.getOrderCountBetween(from, to),
      db.getSoldBagsBetween(from, to),
      db.getBagsReceivedBetween(from, to),
      db.getProductSalesBetween(from, to),
      db.getCustomerSalesBetween(from, to),
      db.getBatchesBetween(from, to),
    ]);

    if (mounted) {
      setState(() {
        _totalSales = results[0] as double;
        _totalPayments = results[1] as double;
        _purchaseCost = results[2] as double;
        _orderCount = results[3] as int;
        _bagsSold = results[4] as double;
        _bagsReceived = results[5] as double;
        _productSales =
            results[6]
                as List<
                  ({
                    String productId,
                    String category,
                    String type,
                    double qtySold,
                    double revenue,
                  })
                >;
        _customerSales =
            results[7]
                as List<
                  ({
                    String customerId,
                    String name,
                    int orderCount,
                    double totalAmount,
                    double totalPaid,
                  })
                >;
        _periodBatches = results[8] as List<Batche>;
        _loaded = true;
      });
    }
  }

  Future<void> _pickDate(bool isFrom) async {
    final picked = await showDatePicker(
      context: context,
      initialDate: isFrom ? _fromDate : _toDate,
      firstDate: DateTime(2020),
      lastDate: DateTime(2030),
      locale: const Locale('ar'),
    );
    if (picked != null) {
      setState(() {
        if (isFrom) {
          _fromDate = picked;
        } else {
          _toDate = DateTime(picked.year, picked.month, picked.day, 23, 59, 59);
        }
        _period = ReportPeriod.custom;
      });
      _loadReport();
    }
  }

  String _periodLabel() => switch (_period) {
    ReportPeriod.monthly => 'شهري',
    ReportPeriod.quarterly => 'ربع سنوي',
    ReportPeriod.semiAnnual => 'نصف سنوي',
    ReportPeriod.annual => 'سنوي',
    ReportPeriod.custom => 'مخصص',
  };

  String _chipLabel(ReportPeriod p) => switch (p) {
    ReportPeriod.monthly => 'شهري',
    ReportPeriod.quarterly => 'ربع سنوي',
    ReportPeriod.semiAnnual => 'نصف سنوي',
    ReportPeriod.annual => 'سنوي',
    ReportPeriod.custom => 'مخصص',
  };

  Future<List<_BatchDisplay>> _loadBatchDisplays() async {
    final db = ref.read(databaseProvider);
    final displays = <_BatchDisplay>[];
    for (final b in _periodBatches) {
      final p = await db.getProductById(b.productId);
      displays.add(
        _BatchDisplay(
          category: p?.category ?? '—',
          type: p?.type ?? '—',
          batch: b,
        ),
      );
    }
    return displays;
  }

  // ── Build ─────────────────────────────────────────────────────────────────

  Widget _buildContent(BuildContext context) {
    final profit = _totalSales - _purchaseCost;
    final outstanding = _totalSales - _totalPayments;
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final neo = NeoTheme(isDark);

    return AppScreenLayout(
      title: 'الجرد والتقارير',
      neo: neo,
      actions: [
        AppHeaderButton(
          label: 'تحديث',
          icon: Icons.refresh,
          neo: neo,
          onTap: _loadReport,
        ),
      ],
      body: Column(
        children: [
          // ── Period selector bar ────────────────────────────────────────────
          Container(
            color: Theme.of(context).colorScheme.primary.withAlpha(15),
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
            child: Row(
              children: [
                const Icon(Icons.date_range, size: 20),
                const SizedBox(width: 8),
                const Text(
                  'الفترة:',
                  style: TextStyle(fontWeight: FontWeight.bold),
                ),
                const SizedBox(width: 12),
                ...ReportPeriod.values.map(
                  (p) => Padding(
                    padding: const EdgeInsets.only(left: 4),
                    child: ChoiceChip(
                      label: Text(
                        _chipLabel(p),
                        style: const TextStyle(fontSize: 12),
                      ),
                      selected: _period == p,
                      onSelected: (selected) {
                        if (selected) {
                          setState(() => _period = p);
                          _updateDatesForPeriod();
                        }
                      },
                      visualDensity: VisualDensity.compact,
                    ),
                  ),
                ),
                const Spacer(),
                OutlinedButton.icon(
                  icon: const Icon(Icons.calendar_today, size: 16),
                  label: Text(
                    formatDateShort(_fromDate.millisecondsSinceEpoch),
                  ),
                  onPressed: () => _pickDate(true),
                ),
                const Padding(
                  padding: EdgeInsets.symmetric(horizontal: 8),
                  child: Text(
                    'إلى',
                    style: TextStyle(fontWeight: FontWeight.bold),
                  ),
                ),
                OutlinedButton.icon(
                  icon: const Icon(Icons.calendar_today, size: 16),
                  label: Text(formatDateShort(_toDate.millisecondsSinceEpoch)),
                  onPressed: () => _pickDate(false),
                ),
              ],
            ),
          ),

          // ── Report content ─────────────────────────────────────────────────
          if (!_loaded)
            const Expanded(child: AppLoading())
          else
            Expanded(
              child: SingleChildScrollView(
                padding: const EdgeInsets.all(16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    // Report header
                    Container(
                      padding: const EdgeInsets.all(12),
                      decoration: BoxDecoration(
                        color: isDark
                            ? AppColors.tableHeaderDark
                            : Colors.brown.shade50,
                        borderRadius: BorderRadius.circular(8),
                        border: Border.all(
                          color: isDark
                              ? const Color(0xFF3A4060)
                              : Colors.brown.shade200,
                        ),
                      ),
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          const Icon(Icons.assessment, color: AppColors.coffee),
                          const SizedBox(width: 8),
                          Text(
                            'تقرير ${_periodLabel()} — من ${formatDateShort(_fromDate.millisecondsSinceEpoch)} إلى ${formatDateShort(_toDate.millisecondsSinceEpoch)}',
                            style: const TextStyle(
                              fontSize: 16,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 16),

                    // Summary cards row 1
                    Row(
                      children: [
                        _card(
                          'إجمالي المبيعات',
                          formatCurrency(_totalSales),
                          Icons.trending_up,
                          AppColors.success,
                        ),
                        _card(
                          'إجمالي المدفوعات',
                          formatCurrency(_totalPayments),
                          Icons.payments,
                          AppColors.info,
                        ),
                        _card(
                          'المستحقات',
                          formatCurrency(outstanding),
                          Icons.account_balance_wallet,
                          outstanding > 0
                              ? AppColors.danger
                              : AppColors.success,
                        ),
                        _card(
                          'الربح',
                          formatCurrency(profit),
                          Icons.monetization_on,
                          profit >= 0
                              ? const Color(0xFF00897B)
                              : AppColors.danger,
                        ),
                      ],
                    ),
                    const SizedBox(height: 12),

                    // Summary cards row 2
                    Row(
                      children: [
                        _card(
                          'تكلفة المشتريات',
                          formatCurrency(_purchaseCost),
                          Icons.shopping_cart,
                          AppColors.warning,
                        ),
                        _card(
                          'عدد الطلبات',
                          '$_orderCount',
                          Icons.receipt_long,
                          const Color(0xFFFB8C00),
                        ),
                        _card(
                          'وحدات مباعة',
                          fmtQty(_bagsSold),
                          Icons.sell,
                          const Color(0xFF8E24AA),
                        ),
                        _card(
                          'وحدات مستلمة',
                          fmtQty(_bagsReceived),
                          Icons.inventory_2,
                          AppColors.info,
                        ),
                      ],
                    ),
                    const SizedBox(height: 12),

                    Row(
                      children: [
                        _card(
                          'هامش الربح',
                          _totalSales > 0
                              ? '${(profit / _totalSales * 100).toStringAsFixed(1)}%'
                              : '0%',
                          Icons.pie_chart,
                          const Color(0xFF8E24AA),
                        ),
                        _card(
                          'دفعات مستلمة',
                          '${_periodBatches.length}',
                          Icons.local_shipping,
                          AppColors.coffee,
                        ),
                        const Expanded(child: SizedBox()),
                        const Expanded(child: SizedBox()),
                      ],
                    ),
                    const SizedBox(height: 24),

                    // Product sales table
                    _sectionCard(
                      title: 'مبيعات المنتجات في الفترة',
                      icon: Icons.coffee,
                      neo: neo,
                      isDark: isDark,
                      child: _productSales.isEmpty
                          ? const Padding(
                              padding: EdgeInsets.all(16),
                              child: Text('لا توجد مبيعات في هذه الفترة'),
                            )
                          : SingleChildScrollView(
                              scrollDirection: Axis.horizontal,
                              child: DataTable(
                                border: tableBorder(borderColor: neo.divider),
                                headingRowColor: WidgetStateProperty.all(
                                  isDark
                                      ? AppColors.tableHeaderDark
                                      : Colors.brown.shade50,
                                ),
                                dataRowColor: WidgetStateProperty.resolveWith(
                                  (_) => neo.bg,
                                ),
                                columns: [
                                  cCol('#'),
                                  cCol('الصنف'),
                                  cCol('النوع'),
                                  cCol('الكمية المباعة'),
                                  cCol('الإيرادات'),
                                  cCol('النسبة'),
                                ],
                                rows: _productSales.asMap().entries.map((e) {
                                  final p = e.value;
                                  final pct = _totalSales > 0
                                      ? (p.revenue / _totalSales * 100)
                                      : 0.0;
                                  return DataRow(
                                    cells: [
                                      cCellText('${e.key + 1}'),
                                      cCellText(
                                        p.category,
                                        style: const TextStyle(
                                          fontWeight: FontWeight.bold,
                                        ),
                                      ),
                                      cCellText(p.type),
                                      cCellText('${fmtQty(p.qtySold)} وحدة'),
                                      cCellText(
                                        formatCurrency(p.revenue),
                                        style: const TextStyle(
                                          fontWeight: FontWeight.bold,
                                        ),
                                      ),
                                      cCell(
                                        SizedBox(
                                          width: 120,
                                          child: Row(
                                            children: [
                                              Expanded(
                                                child: LinearProgressIndicator(
                                                  value: pct / 100,
                                                  backgroundColor:
                                                      Colors.grey.shade200,
                                                  color: AppColors.coffee,
                                                ),
                                              ),
                                              const SizedBox(width: 8),
                                              Text(
                                                '${pct.toStringAsFixed(1)}%',
                                                style: const TextStyle(
                                                  fontSize: 12,
                                                ),
                                              ),
                                            ],
                                          ),
                                        ),
                                      ),
                                    ],
                                  );
                                }).toList(),
                              ),
                            ),
                    ),
                    const SizedBox(height: 16),

                    // Customer sales table
                    _sectionCard(
                      title: 'مبيعات العملاء في الفترة',
                      icon: Icons.people,
                      neo: neo,
                      isDark: isDark,
                      child: _customerSales.isEmpty
                          ? const Padding(
                              padding: EdgeInsets.all(16),
                              child: Text('لا توجد مبيعات في هذه الفترة'),
                            )
                          : SingleChildScrollView(
                              scrollDirection: Axis.horizontal,
                              child: DataTable(
                                border: tableBorder(borderColor: neo.divider),
                                headingRowColor: WidgetStateProperty.all(
                                  isDark
                                      ? AppColors.tableHeaderDark
                                      : Colors.blue.shade50,
                                ),
                                dataRowColor: WidgetStateProperty.resolveWith(
                                  (_) => neo.bg,
                                ),
                                columns: [
                                  cCol('#'),
                                  cCol('العميل'),
                                  cCol('الطلبات'),
                                  cCol('الإجمالي'),
                                  cCol('المدفوع'),
                                  cCol('المستحق'),
                                ],
                                rows: _customerSales.asMap().entries.map((e) {
                                  final c = e.value;
                                  final owed = c.totalAmount - c.totalPaid;
                                  return DataRow(
                                    cells: [
                                      cCellText('${e.key + 1}'),
                                      cCellText(
                                        c.name,
                                        style: const TextStyle(
                                          fontWeight: FontWeight.bold,
                                        ),
                                      ),
                                      cCellText('${c.orderCount}'),
                                      cCellText(formatCurrency(c.totalAmount)),
                                      cCellText(
                                        formatCurrency(c.totalPaid),
                                        style: const TextStyle(
                                          color: AppColors.success,
                                        ),
                                      ),
                                      cCellText(
                                        formatCurrency(owed),
                                        style: TextStyle(
                                          color: owed > 0
                                              ? AppColors.danger
                                              : AppColors.success,
                                          fontWeight: FontWeight.bold,
                                        ),
                                      ),
                                    ],
                                  );
                                }).toList(),
                              ),
                            ),
                    ),
                    const SizedBox(height: 16),

                    // Batches received table
                    _sectionCard(
                      title: 'الدفعات المستلمة في الفترة',
                      icon: Icons.local_shipping,
                      neo: neo,
                      isDark: isDark,
                      child: _periodBatches.isEmpty
                          ? const Padding(
                              padding: EdgeInsets.all(16),
                              child: Text('لا توجد دفعات في هذه الفترة'),
                            )
                          : FutureBuilder<List<_BatchDisplay>>(
                              future: _loadBatchDisplays(),
                              builder: (_, snap) {
                                if (!snap.hasData) return const AppLoading();
                                return SingleChildScrollView(
                                  scrollDirection: Axis.horizontal,
                                  child: DataTable(
                                    border: tableBorder(
                                      borderColor: neo.divider,
                                    ),
                                    headingRowColor: WidgetStateProperty.all(
                                      isDark
                                          ? AppColors.tableHeaderDark
                                          : Colors.orange.shade50,
                                    ),
                                    dataRowColor:
                                        WidgetStateProperty.resolveWith(
                                          (_) => neo.bg,
                                        ),
                                    columnSpacing: 16,
                                    columns: [
                                      cCol('#'),
                                      cCol('الصنف'),
                                      cCol('النوع'),
                                      cCol('النسبة'),
                                      cCol('كراتين'),
                                      cCol('أكياس'),
                                      cCol('تكلفة/كرتونة'),
                                      cCol('التاريخ'),
                                    ],
                                    rows: snap.data!.asMap().entries.map((e) {
                                      final d = e.value;
                                      return DataRow(
                                        cells: [
                                          cCellText('${e.key + 1}'),
                                          cCellText(
                                            d.category,
                                            style: const TextStyle(
                                              fontWeight: FontWeight.bold,
                                            ),
                                          ),
                                          cCellText(d.type),
                                          cCellText(
                                            d.batch.blendRatio.isEmpty
                                                ? '-'
                                                : d.batch.blendRatio,
                                          ),
                                          cCellText(
                                            '${d.batch.cartonsReceived}',
                                          ),
                                          cCellText(
                                            fmtQty(d.batch.quantityReceived),
                                          ),
                                          cCellText(
                                            formatCurrency(
                                              d.batch.cartonPurchasePrice,
                                            ),
                                          ),
                                          cCellText(
                                            formatDateShort(d.batch.entryDate),
                                          ),
                                        ],
                                      );
                                    }).toList(),
                                  ),
                                );
                              },
                            ),
                    ),
                    const SizedBox(height: 32),
                  ],
                ),
              ),
            ),
        ],
      ),
    );
  }

  // ── Sub-widgets ────────────────────────────────────────────────────────────

  Widget _card(String title, String value, IconData icon, Color color) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final neo = NeoTheme(isDark);
    return Expanded(
      child: Padding(
        padding: const EdgeInsets.only(right: 8),
        child: NeoBox(
          neo: neo,
          padding: const EdgeInsets.all(14),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Container(
                width: 34,
                height: 34,
                decoration: BoxDecoration(
                  color: color.withAlpha(isDark ? 40 : 30),
                  shape: BoxShape.circle,
                ),
                child: Icon(
                  icon,
                  color: isDark ? color.withAlpha(220) : color,
                  size: 18,
                ),
              ),
              const SizedBox(height: 8),
              Text(title, style: TextStyle(color: neo.textSub, fontSize: 11)),
              const SizedBox(height: 2),
              Text(
                value,
                style: TextStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.bold,
                  color: isDark ? color.withAlpha(220) : color,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _sectionCard({
    required String title,
    required IconData icon,
    required Widget child,
    required NeoTheme neo,
    required bool isDark,
  }) => NeoBox(
    neo: neo,
    padding: const EdgeInsets.all(16),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Icon(icon, color: AppColors.coffee, size: 22),
            const SizedBox(width: 8),
            Text(
              title,
              style: TextStyle(
                fontSize: 16,
                fontWeight: FontWeight.bold,
                color: neo.text,
              ),
            ),
          ],
        ),
        Divider(color: neo.divider),
        child,
      ],
    ),
  );
}

// ─── Value Objects ─────────────────────────────────────────────────────────────

class _BatchDisplay {
  final String category;
  final String type;
  final Batche batch;
  const _BatchDisplay({
    required this.category,
    required this.type,
    required this.batch,
  });
}
