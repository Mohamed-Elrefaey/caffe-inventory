import 'dart:async';
import 'dart:io';
import 'dart:math';

import 'package:drift/drift.dart';
import 'package:drift/native.dart';
import 'package:path_provider/path_provider.dart';
import 'package:path/path.dart' as p;

import 'tables.dart';
part 'app_database.g.dart';

/// بيانات إحصائيات الداشبورد — تُعاد من watchDashboardStats()
class DashboardStatsData {
  final double totalSales;
  final double totalPayments;
  final double outstanding;
  final int totalStock;
  final int productCount;
  final int customerCount;
  final int orderCount;
  final double estimatedProfit;
  final double realizedProfit;
  final double purchaseCost;
  final List<({String customerId, String name, double balance})> debtors;
  const DashboardStatsData({
    required this.totalSales,
    required this.totalPayments,
    required this.outstanding,
    required this.totalStock,
    required this.productCount,
    required this.customerCount,
    required this.orderCount,
    required this.estimatedProfit,
    required this.realizedProfit,
    required this.purchaseCost,
    required this.debtors,
  });
  double get margin => totalSales > 0 ? realizedProfit / totalSales * 100 : 0.0;
}

@DriftDatabase(
  tables: [
    Products,
    Batches,
    Customers,
    ExitOrders,
    ExitOrderItems,
    CustomerPayments,
  ],
)
class AppDatabase extends _$AppDatabase {
  AppDatabase() : super(_openConnection());

  static final Random _random = Random.secure();

  /// للاختبارات فقط — قاعدة بيانات في الذاكرة
  AppDatabase.forTesting(super.executor);

  @override
  int get schemaVersion => 7;

  @override
  MigrationStrategy get migration => MigrationStrategy(
    onCreate: (m) async {
      await m.createAll();
    },
    onUpgrade: (m, from, to) async {
      if (from < 6) {
        // v6: أضفنا exitOrderId (nullable) إلى customer_payments
        await m.addColumn(customerPayments, customerPayments.exitOrderId);
      }
      if (from < 7) {
        // v7: أضفنا discountType + discountAmount إلى exit_orders
        await m.addColumn(exitOrders, exitOrders.discountType);
        await m.addColumn(exitOrders, exitOrders.discountAmount);
      }
    },
  );

  // === Products (صنف + نوع) ===

  Future<List<Product>> getAllProducts() => select(products).get();

  Stream<List<Product>> watchAllProducts() => select(products).watch();

  Future<Product?> getProductByCategoryAndType({
    required String category,
    required String type,
  }) {
    return (select(products)
          ..where((p) => p.category.equals(category) & p.type.equals(type)))
        .getSingleOrNull();
  }

  Future<int> insertProduct(ProductsCompanion entry) =>
      into(products).insert(entry);

  Future<bool> updateProduct(ProductsCompanion entry) =>
      update(products).replace(entry);

  /// حذف منتج مع جميع دفعاته (cascade)
  Future<void> deleteProduct(String id) => transaction(() async {
    await (delete(batches)..where((b) => b.productId.equals(id))).go();
    await (delete(products)..where((p) => p.id.equals(id))).go();
  });

  /// حذف منتج قوي (إداري) — يمسح المنتج والدفعات، ويحفظ أوامر البيع القديمة كما هي.
  /// يعرض مجموع الكميات المتبقية عبر جميع الدفعات للاستخدام في التنبيه.
  Future<double> getTotalStockForProduct(String productId) async {
    final q = await (select(
      batches,
    )..where((b) => b.productId.equals(productId))).get();
    return q.fold<double>(0, (s, b) => s + b.quantityRemaining);
  }

  /// حذف منتج قوي — يحذف الدفعات والمنتج، ويترك أوامر البيع القديمة كما هي.
  /// عناصر أوامر البيع ستشير لمنتج/دفعة محذوفين، لكن الطلب الأصلي (المبلغ، التاريخ، العميل) يبقى.
  Future<void> forceDeleteProduct(String productId) => transaction(() async {
    await (delete(batches)..where((b) => b.productId.equals(productId))).go();
    await (delete(products)..where((p) => p.id.equals(productId))).go();
  });

  Future<Product?> getProductById(String id) =>
      (select(products)..where((p) => p.id.equals(id))).getSingleOrNull();

  // === Batches ===

  Future<List<Batche>> getBatchesForProduct(String productId) =>
      (select(batches)
            ..where((b) => b.productId.equals(productId))
            ..orderBy([(b) => OrderingTerm.asc(b.entryDate)]))
          .get();

  Stream<List<Batche>> watchBatchesForProduct(String productId) =>
      (select(batches)
            ..where((b) => b.productId.equals(productId))
            ..orderBy([(b) => OrderingTerm.asc(b.entryDate)]))
          .watch();

  Future<List<Batche>> getActiveBatchesForProduct(String productId) =>
      (select(batches)
            ..where(
              (b) =>
                  b.productId.equals(productId) &
                  b.quantityRemaining.isBiggerThanValue(0),
            )
            ..orderBy([(b) => OrderingTerm.asc(b.entryDate)]))
          .get();

  Future<Batche?> getBatchById(String id) =>
      (select(batches)..where((b) => b.id.equals(id))).getSingleOrNull();

  Future<List<Batche>> getAllBatches() =>
      (select(batches)..orderBy([(b) => OrderingTerm.desc(b.entryDate)])).get();

  Stream<List<Batche>> watchAllBatches() => (select(
    batches,
  )..orderBy([(b) => OrderingTerm.desc(b.entryDate)])).watch();

  Future<int> insertBatch(BatchesCompanion entry) =>
      into(batches).insert(entry);

  Future<bool> updateBatch(BatchesCompanion entry) =>
      update(batches).replace(entry);

  // === Customers ===

  Future<List<Customer>> getAllCustomers() => select(customers).get();

  Stream<List<Customer>> watchAllCustomers() => select(customers).watch();

  Future<int> insertCustomer(CustomersCompanion entry) =>
      into(customers).insert(entry);

  /// Convenience helper: create a new customer and return its generated UUID.
  Future<String> insertNewCustomer({
    required String name,
    required String phone,
  }) async {
    final id = _uuid();
    await insertCustomer(
      CustomersCompanion(
        id: Value(id),
        name: Value(name),
        phone: Value(phone),
        createdAt: Value(DateTime.now().millisecondsSinceEpoch),
      ),
    );
    return id;
  }

  Future<bool> updateCustomer(CustomersCompanion entry) =>
      update(customers).replace(entry);

  /// حذف عميل مع جميع طلبياته ودفعاته (cascade)
  Future<void> deleteCustomer(String id) => transaction(() async {
    // احذف بنود الطلبيات أولاً
    final orders = await (select(
      exitOrders,
    )..where((o) => o.customerId.equals(id))).get();
    for (final o in orders) {
      await restoreAndDeleteItems(o.id);
    }
    // احذف الطلبيات والدفعات والعميل
    await (delete(exitOrders)..where((o) => o.customerId.equals(id))).go();
    await (delete(
      customerPayments,
    )..where((p) => p.customerId.equals(id))).go();
    await (delete(customers)..where((c) => c.id.equals(id))).go();
  });

  Future<Customer?> getCustomerByPhone(String phone) => (select(
    customers,
  )..where((c) => c.phone.equals(phone))).getSingleOrNull();

  // === Exit Orders ===

  Future<List<ExitOrder>> getOrdersForCustomer(String customerId) =>
      (select(exitOrders)
            ..where((o) => o.customerId.equals(customerId))
            ..orderBy([(o) => OrderingTerm.desc(o.orderDate)]))
          .get();

  Stream<List<ExitOrder>> watchAllExitOrders() => (select(
    exitOrders,
  )..orderBy([(o) => OrderingTerm.desc(o.orderDate)])).watch();

  Future<List<ExitOrder>> getAllExitOrders() => (select(
    exitOrders,
  )..orderBy([(o) => OrderingTerm.desc(o.orderDate)])).get();

  Future<int> insertExitOrder(ExitOrdersCompanion entry) =>
      into(exitOrders).insert(entry);

  Future<bool> updateExitOrder(ExitOrdersCompanion entry) =>
      update(exitOrders).replace(entry);

  // === Exit Order Items ===

  Future<List<ExitOrderItem>> getItemsForOrder(String orderId) => (select(
    exitOrderItems,
  )..where((i) => i.exitOrderId.equals(orderId))).get();

  Future<int> insertExitOrderItem(ExitOrderItemsCompanion entry) =>
      into(exitOrderItems).insert(entry);

  // === Customer Payments ===

  Future<List<CustomerPayment>> getPaymentsForCustomer(String customerId) =>
      (select(customerPayments)
            ..where((p) => p.customerId.equals(customerId))
            ..orderBy([(p) => OrderingTerm.desc(p.paymentDate)]))
          .get();

  Future<int> insertPayment(CustomerPaymentsCompanion entry) =>
      into(customerPayments).insert(entry);

  Stream<List<CustomerPayment>> watchAllPayments() => (select(
    customerPayments,
  )..orderBy([(p) => OrderingTerm.desc(p.paymentDate)])).watch();

  // === Balances & Stock ===

  Future<double> getCustomerBalance(String customerId) async {
    final salesQuery = selectOnly(exitOrders)
      ..addColumns([exitOrders.totalAmount.sum()])
      ..where(exitOrders.customerId.equals(customerId));
    final salesResult = await salesQuery.getSingle();
    final totalSales = salesResult.read(exitOrders.totalAmount.sum()) ?? 0.0;

    final paymentsQuery = selectOnly(customerPayments)
      ..addColumns([customerPayments.amount.sum()])
      ..where(customerPayments.customerId.equals(customerId));
    final paymentsResult = await paymentsQuery.getSingle();
    final totalPayments =
        paymentsResult.read(customerPayments.amount.sum()) ?? 0.0;

    return totalSales - totalPayments;
  }

  Future<int> getTotalStock(String productId) async {
    final query = selectOnly(batches)
      ..addColumns([batches.quantityRemaining.sum()])
      ..where(batches.productId.equals(productId));
    final result = await query.getSingle();
    return (result.read(batches.quantityRemaining.sum()) ?? 0).toInt();
  }

  /// FIFO sell — from all batches of a product
  Future<List<({String batchId, double qtySold, double unitPrice})>>
  sellFromProduct({
    required String productId,
    required double totalToSell,
  }) async {
    final activeBatches = await getActiveBatchesForProduct(productId);
    return _sellFromBatches(activeBatches, totalToSell);
  }

  /// FIFO sell — from specific variant (product + blendRatio + weightPerBag)
  /// [unitType]: 'bag' uses bagSalePrice, 'carton' uses cartonSalePrice
  /// [totalToSell]: always in bags (smallest unit). Caller converts cartons→bags before calling.
  Future<List<({String batchId, double qtySold, double unitPrice})>>
  sellFromVariant({
    required String productId,
    required String blendRatio,
    required double weightPerBag,
    required double totalToSell,
    String unitType = 'bag',
  }) async {
    final activeBatches = await getActiveBatchesForProduct(productId);
    final filtered = activeBatches
        .where(
          (b) => b.blendRatio == blendRatio && b.weightPerBag == weightPerBag,
        )
        .toList();
    return _sellFromBatches(filtered, totalToSell, unitType: unitType);
  }

  Future<List<({String batchId, double qtySold, double unitPrice})>>
  _sellFromBatches(
    List<Batche> activeBatches,
    double totalToSell, {
    String unitType = 'bag',
  }) async {
    double remaining = totalToSell;
    final result = <({String batchId, double qtySold, double unitPrice})>[];

    for (final batch in activeBatches) {
      if (remaining <= 0.001) break;
      final canSell = remaining > batch.quantityRemaining
          ? batch.quantityRemaining
          : remaining;
      final price = unitType == 'carton'
          ? batch.cartonSalePrice
          : batch.bagSalePrice;
      result.add((batchId: batch.id, qtySold: canSell, unitPrice: price));
      await (update(batches)..where((b) => b.id.equals(batch.id))).write(
        BatchesCompanion(
          quantityRemaining: Value(batch.quantityRemaining - canSell),
        ),
      );
      remaining -= canSell;
    }

    if (remaining > 0.001) {
      throw Exception(
        'المخزون غير كافي. مطلوب $totalToSell، ينقص ${remaining.toStringAsFixed(2)}.',
      );
    }

    return result;
  }

  // === Reports ===

  Future<double> getTotalSalesAmount() async {
    final q = selectOnly(exitOrders)
      ..addColumns([exitOrders.totalAmount.sum()]);
    final r = await q.getSingle();
    return r.read(exitOrders.totalAmount.sum()) ?? 0.0;
  }

  Future<double> getTotalPaymentsReceived() async {
    final q = selectOnly(customerPayments)
      ..addColumns([customerPayments.amount.sum()]);
    final r = await q.getSingle();
    return r.read(customerPayments.amount.sum()) ?? 0.0;
  }

  Future<double> getTotalOutstandingBalance() async {
    return await getTotalSalesAmount() - await getTotalPaymentsReceived();
  }

  /// سعر شراء الكيس الواحد — مع حماية من القسمة على صفر
  double _bagPurchasePrice(Batche b) =>
      b.bagsPerCarton > 0 ? b.cartonPurchasePrice / b.bagsPerCarton : 0.0;

  /// Total cost of ALL purchased goods (received)
  Future<double> getTotalPurchaseCost() async {
    final allBatches = await select(batches).get();
    double total = 0;
    for (final b in allBatches) {
      total += _bagPurchasePrice(b) * b.quantityReceived;
    }
    return total;
  }

  /// Cost of SOLD goods only (COGS) = quantitySold × purchasePricePerBag
  Future<double> getCostOfSoldGoods() async {
    final allBatches = await select(batches).get();
    double total = 0;
    for (final b in allBatches) {
      final qtySold = b.quantityReceived - b.quantityRemaining;
      if (qtySold > 0) {
        total += _bagPurchasePrice(b) * qtySold;
      }
    }
    return total;
  }

  /// Estimated profit from remaining stock = Σ qty_remaining × (sale_price − purchase_price)
  Future<double> getEstimatedStockProfit() async {
    final allBatches = await select(batches).get();
    double total = 0;
    for (final b in allBatches) {
      if (b.quantityRemaining > 0) {
        final profitPerBag = b.bagSalePrice - _bagPurchasePrice(b);
        total += profitPerBag * b.quantityRemaining;
      }
    }
    return total;
  }

  /// Realized profit = totalSales − cost of sold goods
  Future<double> getRealizedProfit() async {
    final sales = await getTotalSalesAmount();
    final cogs = await getCostOfSoldGoods();
    return sales - cogs;
  }

  Future<int> getProductCount() async {
    final q = selectOnly(products)..addColumns([products.id.count()]);
    final r = await q.getSingle();
    return r.read(products.id.count()) ?? 0;
  }

  Future<int> getCustomerCount() async {
    final q = selectOnly(customers)..addColumns([customers.id.count()]);
    final r = await q.getSingle();
    return r.read(customers.id.count()) ?? 0;
  }

  Future<int> getOrderCount() async {
    final q = selectOnly(exitOrders)..addColumns([exitOrders.id.count()]);
    final r = await q.getSingle();
    return r.read(exitOrders.id.count()) ?? 0;
  }

  Future<int> getTotalRemainingStock() async {
    final q = selectOnly(batches)
      ..addColumns([batches.quantityRemaining.sum()]);
    final r = await q.getSingle();
    return (r.read(batches.quantityRemaining.sum()) ?? 0).toInt();
  }

  // ─── Stream-based reactive stats (تتحدث تلقائياً عند أي تغيير) ──────────

  Stream<double> watchTotalSalesAmount() =>
      (selectOnly(exitOrders)..addColumns([exitOrders.totalAmount.sum()]))
          .watchSingle()
          .map((r) => r.read(exitOrders.totalAmount.sum()) ?? 0.0);

  Stream<double> watchTotalPaymentsReceived() =>
      (selectOnly(customerPayments)
            ..addColumns([customerPayments.amount.sum()]))
          .watchSingle()
          .map((r) => r.read(customerPayments.amount.sum()) ?? 0.0);

  Stream<int> watchTotalRemainingStock() =>
      (selectOnly(batches)..addColumns([batches.quantityRemaining.sum()]))
          .watchSingle()
          .map((r) => (r.read(batches.quantityRemaining.sum()) ?? 0).toInt());

  Stream<int> watchProductCount() =>
      (selectOnly(products)..addColumns([products.id.count()]))
          .watchSingle()
          .map((r) => r.read(products.id.count()) ?? 0);

  Stream<int> watchCustomerCount() =>
      (selectOnly(customers)..addColumns([customers.id.count()]))
          .watchSingle()
          .map((r) => r.read(customers.id.count()) ?? 0);

  Stream<int> watchOrderCount() =>
      (selectOnly(exitOrders)..addColumns([exitOrders.id.count()]))
          .watchSingle()
          .map((r) => r.read(exitOrders.id.count()) ?? 0);

  /// Stream لجميع إحصائيات الداشبورد — يُعيد قيماً جديدة عند أي تغيير في DB
  Stream<DashboardStatsData> watchDashboardStats() async* {
    // إصدار أولي فوري
    yield await _computeDashboardStats();

    // StreamController يجمع إشعارات التغيير من جميع الجداول
    final ctrl = StreamController<void>(sync: true);
    final subs = <StreamSubscription>[
      watchAllProducts().listen((_) {
        if (!ctrl.isClosed) ctrl.add(null);
      }),
      watchAllBatches().listen((_) {
        if (!ctrl.isClosed) ctrl.add(null);
      }),
      watchAllExitOrders().listen((_) {
        if (!ctrl.isClosed) ctrl.add(null);
      }),
      watchAllPayments().listen((_) {
        if (!ctrl.isClosed) ctrl.add(null);
      }),
      watchAllCustomers().listen((_) {
        if (!ctrl.isClosed) ctrl.add(null);
      }),
    ];

    await for (final _ in ctrl.stream) {
      yield await _computeDashboardStats();
    }
    for (final s in subs) {
      await s.cancel();
    }
    await ctrl.close();
  }

  Future<DashboardStatsData> _computeDashboardStats() async {
    final results = await Future.wait([
      getTotalSalesAmount(),
      getTotalPaymentsReceived(),
      getTotalRemainingStock(),
      getProductCount(),
      getCustomerCount(),
      getOrderCount(),
      getEstimatedStockProfit(),
      getRealizedProfit(),
      getTotalPurchaseCost(),
    ]);
    final debtors = await getCustomersWithOutstandingBalances();
    final sales = results[0] as double;
    final payments = results[1] as double;
    return DashboardStatsData(
      totalSales: sales,
      totalPayments: payments,
      outstanding: sales - payments,
      totalStock: results[2] as int,
      productCount: results[3] as int,
      customerCount: results[4] as int,
      orderCount: results[5] as int,
      estimatedProfit: results[6] as double,
      realizedProfit: results[7] as double,
      purchaseCost: results[8] as double,
      debtors: debtors,
    );
  }

  Future<double> getTotalSoldBags() async {
    final allBatches = await select(batches).get();
    double total = 0;
    for (final b in allBatches) {
      total += b.quantityReceived - b.quantityRemaining;
    }
    return total;
  }

  Future<List<({String customerId, String name, double balance})>>
  getCustomersWithOutstandingBalances() async {
    final allCustomers = await getAllCustomers();
    final result = <({String customerId, String name, double balance})>[];
    for (final c in allCustomers) {
      final balance = await getCustomerBalance(c.id);
      if (balance > 0) {
        result.add((customerId: c.id, name: c.name, balance: balance));
      }
    }
    result.sort((a, b) => b.balance.compareTo(a.balance));
    return result;
  }

  // === Date-filtered Reports (for inventory/جرد) ===

  Future<double> getSalesAmountBetween(int fromMs, int toMs) async {
    final q = selectOnly(exitOrders)
      ..addColumns([exitOrders.totalAmount.sum()])
      ..where(
        exitOrders.orderDate.isBiggerOrEqualValue(fromMs) &
            exitOrders.orderDate.isSmallerOrEqualValue(toMs),
      );
    final r = await q.getSingle();
    return r.read(exitOrders.totalAmount.sum()) ?? 0.0;
  }

  Future<double> getPaymentsReceivedBetween(int fromMs, int toMs) async {
    final q = selectOnly(customerPayments)
      ..addColumns([customerPayments.amount.sum()])
      ..where(
        customerPayments.paymentDate.isBiggerOrEqualValue(fromMs) &
            customerPayments.paymentDate.isSmallerOrEqualValue(toMs),
      );
    final r = await q.getSingle();
    return r.read(customerPayments.amount.sum()) ?? 0.0;
  }

  Future<int> getOrderCountBetween(int fromMs, int toMs) async {
    final q = selectOnly(exitOrders)
      ..addColumns([exitOrders.id.count()])
      ..where(
        exitOrders.orderDate.isBiggerOrEqualValue(fromMs) &
            exitOrders.orderDate.isSmallerOrEqualValue(toMs),
      );
    final r = await q.getSingle();
    return r.read(exitOrders.id.count()) ?? 0;
  }

  Future<List<ExitOrder>> getOrdersBetween(int fromMs, int toMs) =>
      (select(exitOrders)
            ..where(
              (o) =>
                  o.orderDate.isBiggerOrEqualValue(fromMs) &
                  o.orderDate.isSmallerOrEqualValue(toMs),
            )
            ..orderBy([(o) => OrderingTerm.desc(o.orderDate)]))
          .get();

  Future<List<Batche>> getBatchesBetween(int fromMs, int toMs) =>
      (select(batches)
            ..where(
              (b) =>
                  b.entryDate.isBiggerOrEqualValue(fromMs) &
                  b.entryDate.isSmallerOrEqualValue(toMs),
            )
            ..orderBy([(b) => OrderingTerm.desc(b.entryDate)]))
          .get();

  Future<double> getPurchaseCostBetween(int fromMs, int toMs) async {
    final periodBatches = await getBatchesBetween(fromMs, toMs);
    double total = 0;
    for (final b in periodBatches) {
      total += _bagPurchasePrice(b) * b.quantityReceived;
    }
    return total;
  }

  Future<double> getBagsReceivedBetween(int fromMs, int toMs) async {
    final q = selectOnly(batches)
      ..addColumns([batches.quantityReceived.sum()])
      ..where(
        batches.entryDate.isBiggerOrEqualValue(fromMs) &
            batches.entryDate.isSmallerOrEqualValue(toMs),
      );
    final r = await q.getSingle();
    return r.read(batches.quantityReceived.sum()) ?? 0.0;
  }

  /// Get sold units count in a period from exit order items
  Future<double> getSoldBagsBetween(int fromMs, int toMs) async {
    final orders = await getOrdersBetween(fromMs, toMs);
    double total = 0;
    for (final o in orders) {
      final items = await getItemsForOrder(o.id);
      for (final item in items) {
        total += item.quantity;
      }
    }
    return total;
  }

  /// Per-product sales summary for a period
  Future<
    List<
      ({
        String productId,
        String category,
        String type,
        double qtySold,
        double revenue,
      })
    >
  >
  getProductSalesBetween(int fromMs, int toMs) async {
    final orders = await getOrdersBetween(fromMs, toMs);
    final map = <String, ({double qtySold, double revenue})>{};
    for (final o in orders) {
      final items = await getItemsForOrder(o.id);
      for (final item in items) {
        final prev = map[item.productId];
        map[item.productId] = (
          qtySold: (prev?.qtySold ?? 0) + item.quantity,
          revenue: (prev?.revenue ?? 0) + item.lineTotal,
        );
      }
    }
    final result =
        <
          ({
            String productId,
            String category,
            String type,
            double qtySold,
            double revenue,
          })
        >[];
    for (final entry in map.entries) {
      final product = await getProductById(entry.key);
      if (product != null) {
        result.add((
          productId: entry.key,
          category: product.category,
          type: product.type,
          qtySold: entry.value.qtySold,
          revenue: entry.value.revenue,
        ));
      }
    }
    result.sort((a, b) => b.revenue.compareTo(a.revenue));
    return result;
  }

  /// Per-customer sales summary for a period
  Future<
    List<
      ({
        String customerId,
        String name,
        int orderCount,
        double totalAmount,
        double totalPaid,
      })
    >
  >
  getCustomerSalesBetween(int fromMs, int toMs) async {
    final orders = await getOrdersBetween(fromMs, toMs);
    final map =
        <String, ({int orderCount, double totalAmount, double totalPaid})>{};
    for (final o in orders) {
      final prev = map[o.customerId];
      map[o.customerId] = (
        orderCount: (prev?.orderCount ?? 0) + 1,
        totalAmount: (prev?.totalAmount ?? 0) + o.totalAmount,
        totalPaid: (prev?.totalPaid ?? 0) + o.paidAmount,
      );
    }
    // تحميل كل العملاء مرة واحدة خارج الحلقة — O(N) بدلاً من O(N²)
    final allCusts = await getAllCustomers();
    final custMap = {for (final c in allCusts) c.id: c};
    final result =
        <
          ({
            String customerId,
            String name,
            int orderCount,
            double totalAmount,
            double totalPaid,
          })
        >[];
    for (final entry in map.entries) {
      final cust = custMap[entry.key];
      result.add((
        customerId: entry.key,
        name: cust?.name ?? 'غير معروف',
        orderCount: entry.value.orderCount,
        totalAmount: entry.value.totalAmount,
        totalPaid: entry.value.totalPaid,
      ));
    }
    result.sort((a, b) => b.totalAmount.compareTo(a.totalAmount));
    return result;
  }

  // === Atomic sale helpers (DRY + transaction-safe) ===

  /// بيانات عنصر واحد في أمر البيع — تُمرَّر من الـ presentation layer
  // ignore: library_private_types_in_public_api

  /// إنشاء أمر بيع كامل (FIFO + items + order + optional payment) في transaction واحدة
  /// يعيد [orderId] + [totalAmount] (بعد الخصم)
  Future<({String orderId, double totalAmount})> createSaleOrder({
    required String customerId,
    required List<
      ({
        String productId,
        String blendRatio,
        double weightPerBag,
        int bagsPerCarton,
        double quantity,
        String unitType,
      })
    >
    lineItems,
    required double paidAmount,
    String discountType = 'none',
    double discountValue = 0,
  }) async {
    return transaction(() async {
      final orderId = _uuid();
      double totalAmount = 0;
      final now = DateTime.now().millisecondsSinceEpoch;

      for (final item in lineItems) {
        final isCarton = item.unitType == 'carton';
        final bagsToSell = isCarton
            ? item.quantity * item.bagsPerCarton
            : item.quantity;
        final fifoResult = await sellFromVariant(
          productId: item.productId,
          blendRatio: item.blendRatio,
          weightPerBag: item.weightPerBag,
          totalToSell: bagsToSell,
          unitType: item.unitType,
        );
        for (final sale in fifoResult) {
          final displayQty = isCarton
              ? sale.qtySold / item.bagsPerCarton
              : sale.qtySold;
          final lineTotal = displayQty * sale.unitPrice;
          totalAmount += lineTotal;
          await into(exitOrderItems).insert(
            ExitOrderItemsCompanion(
              id: Value(_uuid()),
              exitOrderId: Value(orderId),
              productId: Value(item.productId),
              batchId: Value(sale.batchId),
              unitType: Value(item.unitType),
              quantity: Value(displayQty),
              unitPrice: Value(sale.unitPrice),
              lineTotal: Value(lineTotal),
            ),
          );
        }
      }

      // ── حساب الخصم ──────────────────────────────────────────────────
      final double discountActual;
      if (discountType == 'percent' && discountValue > 0) {
        discountActual = totalAmount * discountValue / 100;
      } else if (discountType == 'amount' && discountValue > 0) {
        discountActual = discountValue.clamp(0, totalAmount);
      } else {
        discountActual = 0;
      }
      final double finalTotal = totalAmount - discountActual;

      final status = paidAmount >= finalTotal
          ? 'paid'
          : paidAmount > 0
          ? 'partial'
          : 'unpaid';
      await into(exitOrders).insert(
        ExitOrdersCompanion(
          id: Value(orderId),
          customerId: Value(customerId),
          orderDate: Value(now),
          totalAmount: Value(finalTotal),
          paidAmount: Value(paidAmount),
          status: Value(status),
          discountType: Value(discountType),
          discountAmount: Value(discountActual),
        ),
      );

      if (paidAmount > 0) {
        await into(customerPayments).insert(
          CustomerPaymentsCompanion(
            id: Value(_uuid()),
            customerId: Value(customerId),
            amount: Value(paidAmount),
            paymentDate: Value(now),
            notes: const Value('دفعة مع أمر بيع'),
            exitOrderId: Value(orderId), // ربط الدفعة بالطلبية
          ),
        );
      }

      return (orderId: orderId, totalAmount: finalTotal);
    });
  }

  /// تعديل أمر بيع: استعادة المخزون الكامل ثم إعادة البيع FIFO في transaction واحدة
  Future<double> editSaleOrder({
    required String orderId,
    required List<
      ({
        String productId,
        String blendRatio,
        double weightPerBag,
        int bagsPerCarton,
        double quantity,
        String unitType,
      })
    >
    lineItems,
    required double paidAmount,
    String discountType = 'none',
    double discountValue = 0,
  }) async {
    return transaction(() async {
      // 1. restore all
      await restoreAndDeleteItems(orderId);
      // 2. re-sell FIFO
      double totalAmount = 0;
      for (final item in lineItems) {
        final isCarton = item.unitType == 'carton';
        final bagsToSell = isCarton
            ? item.quantity * item.bagsPerCarton
            : item.quantity;
        final fifoResult = await sellFromVariant(
          productId: item.productId,
          blendRatio: item.blendRatio,
          weightPerBag: item.weightPerBag,
          totalToSell: bagsToSell,
          unitType: item.unitType,
        );
        for (final sale in fifoResult) {
          final displayQty = isCarton
              ? sale.qtySold / item.bagsPerCarton
              : sale.qtySold;
          final lineTotal = displayQty * sale.unitPrice;
          totalAmount += lineTotal;
          await into(exitOrderItems).insert(
            ExitOrderItemsCompanion(
              id: Value(_uuid()),
              exitOrderId: Value(orderId),
              productId: Value(item.productId),
              batchId: Value(sale.batchId),
              unitType: Value(item.unitType),
              quantity: Value(displayQty),
              unitPrice: Value(sale.unitPrice),
              lineTotal: Value(lineTotal),
            ),
          );
        }
      }
      // 3. حساب الخصم
      final double discountActualEdit;
      if (discountType == 'percent' && discountValue > 0) {
        discountActualEdit = totalAmount * discountValue / 100;
      } else if (discountType == 'amount' && discountValue > 0) {
        discountActualEdit = discountValue.clamp(0, totalAmount);
      } else {
        discountActualEdit = 0;
      }
      final double finalTotalEdit = totalAmount - discountActualEdit;

      // 4. update order record
      final newStatus = paidAmount >= finalTotalEdit
          ? 'paid'
          : paidAmount > 0
          ? 'partial'
          : 'unpaid';
      await (update(exitOrders)..where((o) => o.id.equals(orderId))).write(
        ExitOrdersCompanion(
          totalAmount: Value(finalTotalEdit),
          paidAmount: Value(paidAmount),
          status: Value(newStatus),
          discountType: Value(discountType),
          discountAmount: Value(discountActualEdit),
        ),
      );
      return finalTotalEdit;
    });
  }

  String _uuid() {
    // UUID v4 باستخدام مولّد أرقام عشوائي آمن — الطابع الزمني وحده قد يولّد
    // معرّفات متطابقة عند استدعاءات سريعة متتالية داخل نفس الحلقة
    final b = List<int>.generate(16, (_) => _random.nextInt(256));
    b[6] = (b[6] & 0x0f) | 0x40;
    b[8] = (b[8] & 0x3f) | 0x80;
    String hex(int n) => n.toRadixString(16).padLeft(2, '0');
    return '${hex(b[0])}${hex(b[1])}${hex(b[2])}${hex(b[3])}-'
        '${hex(b[4])}${hex(b[5])}-${hex(b[6])}${hex(b[7])}-'
        '${hex(b[8])}${hex(b[9])}-'
        '${hex(b[10])}${hex(b[11])}${hex(b[12])}${hex(b[13])}${hex(b[14])}${hex(b[15])}';
  }

  // === Edit / Delete helpers ===

  /// Delete a batch (only safe if nothing was sold from it)
  Future<int> deleteBatch(String batchId) =>
      (delete(batches)..where((b) => b.id.equals(batchId))).go();

  /// Check how many bags were sold from a batch
  double soldFromBatch(Batche b) => b.quantityReceived - b.quantityRemaining;

  /// Delete all ExitOrderItems for an order and restore quantityRemaining in batches
  Future<void> restoreAndDeleteItems(String orderId) => transaction(() async {
    final items = await getItemsForOrder(orderId);
    for (final item in items) {
      final batch = await (select(
        batches,
      )..where((b) => b.id.equals(item.batchId))).getSingleOrNull();
      if (batch != null) {
        // المخزون يُحسب بالأكياس — حوِّل عناصر الكرتونة إلى أكياس قبل الاستعادة
        final qtyInBags = item.unitType == 'carton'
            ? item.quantity * batch.bagsPerCarton
            : item.quantity;
        await (update(batches)..where((b) => b.id.equals(item.batchId))).write(
          BatchesCompanion(
            quantityRemaining: Value(batch.quantityRemaining + qtyInBags),
          ),
        );
      }
    }
    await (delete(
      exitOrderItems,
    )..where((i) => i.exitOrderId.equals(orderId))).go();
  });

  /// Delete an exit order: restore all quantities, remove linked payment, then remove order + items
  Future<void> deleteExitOrderWithRestore(String orderId) =>
      transaction(() async {
        await restoreAndDeleteItems(orderId);
        // احذف الدفعة التلقائية المرتبطة بهذه الطلبية (إن وُجدت)
        await (delete(
          customerPayments,
        )..where((p) => p.exitOrderId.equals(orderId))).go();
        await (delete(exitOrders)..where((o) => o.id.equals(orderId))).go();
      });

  /// Update totals on an existing ExitOrder
  Future<void> updateExitOrderRecord({
    required String orderId,
    required double totalAmount,
    required double paidAmount,
    required String status,
  }) async {
    await (update(exitOrders)..where((o) => o.id.equals(orderId))).write(
      ExitOrdersCompanion(
        totalAmount: Value(totalAmount),
        paidAmount: Value(paidAmount),
        status: Value(status),
      ),
    );
  }

  /// Update batch prices / notes (safe to do anytime)
  Future<void> updateBatchPrices({
    required String batchId,
    required double cartonPurchasePrice,
    required double cartonSalePrice,
    required double bagSalePrice,
    required String notes,
  }) async {
    await (update(batches)..where((b) => b.id.equals(batchId))).write(
      BatchesCompanion(
        cartonPurchasePrice: Value(cartonPurchasePrice),
        cartonSalePrice: Value(cartonSalePrice),
        bagSalePrice: Value(bagSalePrice),
        notes: Value(notes),
      ),
    );
  }

  /// تعديل كامل لبيانات الدفعة (بما فيها الكميات) — للاستخدام الإداري
  Future<void> updateBatchFull({
    required String batchId,
    required String blendRatio,
    required double weightPerBag,
    required int bagsPerCarton,
    required int cartonsReceived,
    required double quantityRemaining,
    required double cartonPurchasePrice,
    required double cartonSalePrice,
    required double bagSalePrice,
    required String notes,
  }) async {
    final totalReceived = (cartonsReceived * bagsPerCarton).toDouble();
    await (update(batches)..where((b) => b.id.equals(batchId))).write(
      BatchesCompanion(
        blendRatio: Value(blendRatio),
        weightPerBag: Value(weightPerBag),
        bagsPerCarton: Value(bagsPerCarton),
        cartonsReceived: Value(cartonsReceived),
        quantityReceived: Value(totalReceived),
        quantityRemaining: Value(quantityRemaining.clamp(0, totalReceived)),
        cartonPurchasePrice: Value(cartonPurchasePrice),
        cartonSalePrice: Value(cartonSalePrice),
        bagSalePrice: Value(bagSalePrice),
        notes: Value(notes),
      ),
    );
  }

  /// حذف قوي للدفعة حتى لو تم البيع منها (إداري) — يمسح أيضاً عناصر البيع المرتبطة
  Future<int> forceDeleteBatch(String batchId) async {
    return transaction(() async {
      await (delete(
        exitOrderItems,
      )..where((i) => i.batchId.equals(batchId))).go();
      return (delete(batches)..where((b) => b.id.equals(batchId))).go();
    });
  }

  /// تحديث دفعة عميل
  Future<void> updatePayment({
    required String paymentId,
    required double amount,
    required int paymentDate,
    required String notes,
  }) async {
    await (update(
      customerPayments,
    )..where((p) => p.id.equals(paymentId))).write(
      CustomerPaymentsCompanion(
        amount: Value(amount),
        paymentDate: Value(paymentDate),
        notes: Value(notes),
      ),
    );
  }

  /// حذف دفعة عميل
  Future<int> deletePayment(String paymentId) =>
      (delete(customerPayments)..where((p) => p.id.equals(paymentId))).go();

  /// نشر أسعار البيع الجديدة على الدفعات النشطة لنفس (منتج + نسبة + وزن الكيس).
  /// كل وزن كيس مختلف = سعر مستقل ولا يتم دمجه.
  /// سعر الشراء ما بيتغيرش (تاريخي لكل دفعة).
  Future<int> propagateSalePricesToActiveBatches({
    required String productId,
    required String blendRatio,
    required double weightPerBag,
    required double newBagSalePrice,
    required double newCartonSalePrice,
    String? exceptBatchId,
  }) async {
    final query = update(batches)
      ..where(
        (b) =>
            b.productId.equals(productId) &
            b.blendRatio.equals(blendRatio) &
            b.weightPerBag.equals(weightPerBag) &
            b.quantityRemaining.isBiggerThanValue(0) &
            (exceptBatchId != null
                ? b.id.equals(exceptBatchId).not()
                : const Constant(true)),
      );
    return query.write(
      BatchesCompanion(
        bagSalePrice: Value(newBagSalePrice),
        cartonSalePrice: Value(newCartonSalePrice),
      ),
    );
  }

  /// Delete ALL data
  Future<void> clearAllData() => transaction(() async {
    await delete(exitOrderItems).go();
    await delete(exitOrders).go();
    await delete(customerPayments).go();
    await delete(batches).go();
    await delete(products).go();
    await delete(customers).go();
  });

  /// الحصول على معرّف "زبون عابر" (بيع نقدي) أو إنشاؤه إن لم يكن موجوداً
  static const _walkInId = 'WALK_IN_CUSTOMER';
  Future<String> getOrCreateWalkInCustomer() async {
    final existing = await (select(
      customers,
    )..where((c) => c.id.equals(_walkInId))).getSingleOrNull();
    if (existing != null) return _walkInId;
    await into(customers).insert(
      CustomersCompanion(
        id: const Value(_walkInId),
        name: const Value('زبون عابر'),
        phone: const Value(''),
        address: const Value(''),
        notes: const Value('حساب المبيعات النقدية'),
        createdAt: Value(DateTime.now().millisecondsSinceEpoch),
      ),
    );
    return _walkInId;
  }

  /// مسح كل البيانات ما عدا المنتجات
  Future<void> clearAllDataExceptProducts() => transaction(() async {
    await delete(exitOrderItems).go();
    await delete(exitOrders).go();
    await delete(customerPayments).go();
    await delete(batches).go();
    await delete(customers).go();
    // products تبقى كما هي
  });

  /// حذف الدفعات المعلقة (دفعات أُنشئت مع طلبيات مُحذوفة)
  /// تحذف أي دفعة من نوع "دفعة مع أمر بيع" لا يوجد لها طلبية مقابلة
  Future<int> clearOrphanedOrderPayments() async {
    // الدفعات المعلقة = notes='دفعة مع أمر بيع' AND (exitOrderId IS NULL OR لا توجد طلبية بهذا الـ id)
    final allOrderIds = (await select(
      exitOrders,
    ).get()).map((o) => o.id).toSet();
    final suspect = await (select(
      customerPayments,
    )..where((p) => p.notes.equals('دفعة مع أمر بيع'))).get();
    int deleted = 0;
    for (final p in suspect) {
      final linked = p.exitOrderId;
      // معلقة إذا: لا exitOrderId أو الـ exitOrderId لا يوجد في الطلبيات
      if (linked == null || !allOrderIds.contains(linked)) {
        await (delete(
          customerPayments,
        )..where((cp) => cp.id.equals(p.id))).go();
        deleted++;
      }
    }
    return deleted;
  }
}

LazyDatabase _openConnection() {
  return LazyDatabase(() async {
    final dbFolder = await getApplicationDocumentsDirectory();
    final file = File(p.join(dbFolder.path, 'coffee_inventory.db'));
    return NativeDatabase.createInBackground(file);
  });
}
