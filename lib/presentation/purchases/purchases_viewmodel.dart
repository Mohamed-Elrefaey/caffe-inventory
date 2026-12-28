/// MVVM — ViewModel for Purchases / Batches (أوامر الشراء)
library;

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:drift/drift.dart' show Value;
import 'package:uuid/uuid.dart';

import '../../core/providers.dart';
import '../../core/utils.dart';
import '../../data/database/app_database.dart';

const _uuidGen = Uuid();

// ─── ViewModel ────────────────────────────────────────────────────────────────

class PurchasesViewModel extends AutoDisposeAsyncNotifier<List<Batche>> {
  AppDatabase get _db => ref.read(databaseProvider);

  @override
  Future<List<Batche>> build() => _db.getAllBatches();

  // ── Queries ────────────────────────────────────────────────────────────────

  Future<List<Product>> getAllProducts() => _db.getAllProducts();

  Future<List<Batche>> getBatchesForProduct(String productId) =>
      _db.getBatchesForProduct(productId);

  Future<Product?> getProductById(String id) => _db.getProductById(id);

  // ── Mutations ──────────────────────────────────────────────────────────────

  Future<void> addBatch({
    required String productId,
    required double cartonPurchasePrice,
    required int bagsPerCarton,
    required double weightPerBag,
    required double cartonSalePrice,
    required double bagSalePrice,
    required int cartonsReceived,
    required String blendRatio,
  }) async {
    final quantityReceived = (cartonsReceived * bagsPerCarton).toDouble();
    await _db.insertBatch(
      BatchesCompanion(
        id: Value(_uuidGen.v4()),
        productId: Value(productId),
        blendRatio: Value(blendRatio.trim()),
        cartonPurchasePrice: Value(cartonPurchasePrice),
        bagsPerCarton: Value(bagsPerCarton),
        weightPerBag: Value(weightPerBag),
        cartonSalePrice: Value(cartonSalePrice),
        bagSalePrice: Value(bagSalePrice),
        cartonsReceived: Value(cartonsReceived),
        quantityReceived: Value(quantityReceived),
        quantityRemaining: Value(quantityReceived),
        entryDate: Value(nowMillis()),
      ),
    );
    ref.invalidateSelf();
  }

  Future<void> updateBatch({
    required String batchId,
    required double cartonPurchasePrice,
    required int bagsPerCarton,
    required double weightPerBag,
    required double cartonSalePrice,
    required double bagSalePrice,
  }) async {
    final batch = await _db.getBatchById(batchId);
    if (batch == null) throw Exception('الدفعة غير موجودة');
    await _db.updateBatch(
      BatchesCompanion(
        id: Value(batchId),
        productId: Value(batch.productId),
        blendRatio: Value(batch.blendRatio),
        cartonPurchasePrice: Value(cartonPurchasePrice),
        bagsPerCarton: Value(bagsPerCarton),
        weightPerBag: Value(weightPerBag),
        cartonSalePrice: Value(cartonSalePrice),
        bagSalePrice: Value(bagSalePrice),
        cartonsReceived: Value(batch.cartonsReceived),
        quantityReceived: Value(batch.quantityReceived),
        quantityRemaining: Value(batch.quantityRemaining),
        entryDate: Value(batch.entryDate),
      ),
    );
    ref.invalidateSelf();
  }

  Future<void> deleteBatch(String batchId) async {
    await _db.deleteBatch(batchId);
    ref.invalidateSelf();
  }
}

// ─── Provider ─────────────────────────────────────────────────────────────────

final purchasesViewModelProvider =
    AsyncNotifierProvider.autoDispose<PurchasesViewModel, List<Batche>>(
      PurchasesViewModel.new,
    );
