/// MVVM — ViewModel for Stock (المخزون)
library;

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/providers.dart';
import '../../data/database/app_database.dart';

// ─── State ────────────────────────────────────────────────────────────────────

typedef StockGroup = ({
  Product product,
  List<Batche> batches,
  double totalStock,
  double totalKg,
});

// ─── ViewModel ────────────────────────────────────────────────────────────────

class StockViewModel extends AutoDisposeAsyncNotifier<List<StockGroup>> {
  AppDatabase get _db => ref.read(databaseProvider);

  @override
  Future<List<StockGroup>> build() async {
    final products = await _db.getAllProducts();
    final groups = <StockGroup>[];
    for (final p in products) {
      final batches = await _db.getBatchesForProduct(p.id);
      final totalStock = batches.fold<double>(
        0,
        (s, b) => s + b.quantityRemaining,
      );
      final totalKg = batches.fold<double>(
        0,
        (s, b) => s + b.quantityRemaining * b.weightPerBag,
      );
      groups.add((
        product: p,
        batches: batches,
        totalStock: totalStock,
        totalKg: totalKg,
      ));
    }
    return groups;
  }

  // ── Aggregates ─────────────────────────────────────────────────────────────

  Future<int> getTotalRemainingStock() => _db.getTotalRemainingStock();
  Future<double> getEstimatedStockProfit() => _db.getEstimatedStockProfit();
  Future<double> getTotalPurchaseCost() => _db.getTotalPurchaseCost();
}

// ─── Provider ─────────────────────────────────────────────────────────────────

final stockViewModelProvider =
    AsyncNotifierProvider.autoDispose<StockViewModel, List<StockGroup>>(
      StockViewModel.new,
    );
