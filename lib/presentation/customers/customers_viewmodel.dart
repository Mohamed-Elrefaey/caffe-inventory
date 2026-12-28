/// MVVM — ViewModel for Customers (العملاء)
library;

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:drift/drift.dart' show Value;
import 'package:uuid/uuid.dart';

import '../../core/providers.dart';
import '../../core/utils.dart';
import '../../data/database/app_database.dart';

const _uuidGen = Uuid();

// ─── ViewModel ────────────────────────────────────────────────────────────────

class CustomersViewModel extends AutoDisposeAsyncNotifier<List<Customer>> {
  AppDatabase get _db => ref.read(databaseProvider);

  @override
  Future<List<Customer>> build() => _db.getAllCustomers();

  // ── Queries ────────────────────────────────────────────────────────────────

  Future<double> getCustomerBalance(String customerId) =>
      _db.getCustomerBalance(customerId);

  Future<List<CustomerPayment>> getPaymentsForCustomer(String customerId) =>
      _db.getPaymentsForCustomer(customerId);

  Future<List<ExitOrder>> getOrdersForCustomer(String customerId) =>
      _db.getOrdersForCustomer(customerId);

  Future<Customer?> getCustomerByPhone(String phone) =>
      _db.getCustomerByPhone(phone);

  // ── Mutations ──────────────────────────────────────────────────────────────

  Future<void> addCustomer({
    required String name,
    required String phone,
    String address = '',
    String notes = '',
  }) async {
    await _db.insertCustomer(
      CustomersCompanion(
        id: Value(_uuidGen.v4()),
        name: Value(name.trim()),
        phone: Value(phone.trim()),
        address: Value(address.trim()),
        notes: Value(notes.trim()),
        createdAt: Value(nowMillis()),
      ),
    );
    ref.invalidateSelf();
  }

  Future<void> updateCustomer(Customer c) async {
    await _db.updateCustomer(
      CustomersCompanion(
        id: Value(c.id),
        name: Value(c.name),
        phone: Value(c.phone),
        address: Value(c.address),
        notes: Value(c.notes),
        createdAt: Value(c.createdAt),
      ),
    );
    ref.invalidateSelf();
  }

  Future<void> deleteCustomer(String customerId) async {
    await _db.deleteCustomer(customerId);
    ref.invalidateSelf();
  }

  Future<void> addPayment({
    required String customerId,
    required double amount,
    String notes = '',
  }) async {
    await _db.insertPayment(
      CustomerPaymentsCompanion(
        id: Value(_uuidGen.v4()),
        customerId: Value(customerId),
        amount: Value(amount),
        paymentDate: Value(nowMillis()),
        notes: Value(notes.trim()),
      ),
    );
    ref.invalidateSelf();
  }
}

// ─── Provider ─────────────────────────────────────────────────────────────────

final customersViewModelProvider =
    AsyncNotifierProvider.autoDispose<CustomersViewModel, List<Customer>>(
      CustomersViewModel.new,
    );
