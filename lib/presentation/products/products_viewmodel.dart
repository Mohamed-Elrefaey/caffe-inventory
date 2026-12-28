/// MVVM — ViewModel for Products (المنتجات)
library;

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:drift/drift.dart' show Value;
import 'package:uuid/uuid.dart';

import '../../core/providers.dart';
import '../../core/utils.dart';
import '../../data/database/app_database.dart';

const _uuidGen = Uuid();

// ─── ViewModel ────────────────────────────────────────────────────────────────

class ProductsViewModel extends AutoDisposeAsyncNotifier<List<Product>> {
  AppDatabase get _db => ref.read(databaseProvider);

  @override
  Future<List<Product>> build() => _db.getAllProducts();

  // ── Queries ────────────────────────────────────────────────────────────────

  Future<List<Batche>> getBatchesForProduct(String productId) =>
      _db.getBatchesForProduct(productId);

  // ── Mutations ──────────────────────────────────────────────────────────────

  Future<void> addProduct({
    required String category,
    required String type,
  }) async {
    await _db.insertProduct(
      ProductsCompanion(
        id: Value(_uuidGen.v4()),
        category: Value(category.trim()),
        type: Value(type.trim()),
        createdAt: Value(nowMillis()),
      ),
    );
    ref.invalidateSelf();
  }

  Future<void> updateProduct(Product product) async {
    await _db.updateProduct(
      ProductsCompanion(
        id: Value(product.id),
        category: Value(product.category),
        type: Value(product.type),
        createdAt: Value(product.createdAt),
      ),
    );
    ref.invalidateSelf();
  }

  Future<void> deleteProduct(String productId) async {
    await _db.deleteProduct(productId);
    ref.invalidateSelf();
  }
}

// ─── Provider ─────────────────────────────────────────────────────────────────

final productsViewModelProvider =
    AsyncNotifierProvider.autoDispose<ProductsViewModel, List<Product>>(
      ProductsViewModel.new,
    );
