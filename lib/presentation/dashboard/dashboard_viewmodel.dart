/// MVVM — ViewModel for Dashboard (لوحة التحكم)
library;

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/providers.dart';
import '../../data/database/app_database.dart';

// ─── State ────────────────────────────────────────────────────────────────────

class DashboardStats {
  final double totalSales;
  final double totalPayments;
  final double outstanding;
  final int totalStock;
  final int productCount;
  final int customerCount;
  final int orderCount;
  final double estimatedProfit;
  final double realizedProfit;
  final List<({String customerId, String name, double balance})> debtors;

  const DashboardStats({
    required this.totalSales,
    required this.totalPayments,
    required this.outstanding,
    required this.totalStock,
    required this.productCount,
    required this.customerCount,
    required this.orderCount,
    required this.estimatedProfit,
    required this.realizedProfit,
    required this.debtors,
  });

  double get margin => totalSales > 0 ? realizedProfit / totalSales * 100 : 0.0;
}

// ─── ViewModel ────────────────────────────────────────────────────────────────

class DashboardViewModel extends AutoDisposeAsyncNotifier<DashboardStats> {
  AppDatabase get _db => ref.read(databaseProvider);

  @override
  Future<DashboardStats> build() async {
    final results = await Future.wait([
      _db.getTotalSalesAmount(),
      _db.getTotalPaymentsReceived(),
      _db.getTotalOutstandingBalance(),
      _db.getTotalRemainingStock(),
      _db.getProductCount(),
      _db.getCustomerCount(),
      _db.getOrderCount(),
      _db.getEstimatedStockProfit(),
      _db.getRealizedProfit(),
      _db.getCustomersWithOutstandingBalances(),
    ]);

    return DashboardStats(
      totalSales: results[0] as double,
      totalPayments: results[1] as double,
      outstanding: results[2] as double,
      totalStock: results[3] as int,
      productCount: results[4] as int,
      customerCount: results[5] as int,
      orderCount: results[6] as int,
      estimatedProfit: results[7] as double,
      realizedProfit: results[8] as double,
      debtors:
          results[9]
              as List<({String customerId, String name, double balance})>,
    );
  }

  void refresh() => ref.invalidateSelf();
}

// ─── Provider ─────────────────────────────────────────────────────────────────

final dashboardViewModelProvider =
    AsyncNotifierProvider.autoDispose<DashboardViewModel, DashboardStats>(
      DashboardViewModel.new,
    );
