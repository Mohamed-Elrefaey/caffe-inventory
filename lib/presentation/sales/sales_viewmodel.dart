/// MVVM — ViewModel for Sales (أوامر البيع)
///
/// Handles all business logic for sale orders.
/// The View (SalesScreen) only calls methods here — it never touches the DB directly.
library;

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/providers.dart';
import '../../data/database/app_database.dart';

// ─── State ────────────────────────────────────────────────────────────────────

typedef SaleLineInput = ({
  String productId,
  String blendRatio,
  double weightPerBag,
  int bagsPerCarton,
  double quantity,
  String unitType,
});

// ─── ViewModel ────────────────────────────────────────────────────────────────

class SalesViewModel extends AutoDisposeAsyncNotifier<List<ExitOrder>> {
  AppDatabase get _db => ref.read(databaseProvider);

  @override
  Future<List<ExitOrder>> build() => _db.getAllExitOrders();

  // ── Mutations ──────────────────────────────────────────────────────────────

  /// Creates a new sale order (FIFO + insert in one DB transaction).
  /// Returns `({orderId, totalAmount})` for showing the total in UI.
  Future<({String orderId, double totalAmount})> createOrder({
    required String customerId,
    required List<SaleLineInput> lineItems,
    required double paidAmount,
    String discountType = 'none',
    double discountValue = 0,
  }) async {
    final result = await _db.createSaleOrder(
      customerId: customerId,
      lineItems: lineItems,
      paidAmount: paidAmount,
      discountType: discountType,
      discountValue: discountValue,
    );
    ref.invalidateSelf();
    return result;
  }

  /// Edits an existing order: restores old stock → re-sells with new items.
  /// Returns the new total amount.
  Future<double> editOrder({
    required String orderId,
    required List<SaleLineInput> lineItems,
    required double paidAmount,
    String discountType = 'none',
    double discountValue = 0,
  }) async {
    final total = await _db.editSaleOrder(
      orderId: orderId,
      lineItems: lineItems,
      paidAmount: paidAmount,
      discountType: discountType,
      discountValue: discountValue,
    );
    ref.invalidateSelf();
    return total;
  }

  /// Deletes an order and restores all sold stock to inventory.
  Future<void> deleteOrder(String orderId) async {
    await _db.deleteExitOrderWithRestore(orderId);
    ref.invalidateSelf();
  }

  // ── Queries (delegated to DB) ──────────────────────────────────────────────

  Future<List<ExitOrderItem>> getItemsForOrder(String orderId) =>
      _db.getItemsForOrder(orderId);

  Future<Product?> getProductById(String id) => _db.getProductById(id);

  Future<List<Customer>> getAllCustomers() => _db.getAllCustomers();

  Future<Customer?> getCustomerByPhone(String phone) =>
      _db.getCustomerByPhone(phone);

  Future<String> insertNewCustomer({
    required String name,
    required String phone,
  }) => _db.insertNewCustomer(name: name, phone: phone);
}

// ─── Provider ─────────────────────────────────────────────────────────────────

final salesViewModelProvider =
    AsyncNotifierProvider.autoDispose<SalesViewModel, List<ExitOrder>>(
      SalesViewModel.new,
    );
