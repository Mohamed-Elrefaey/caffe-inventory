/// اختبارات قاعدة البيانات (Drift in-memory)
library;

import 'package:drift/drift.dart' show Value;
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:coffee_inventory/data/database/app_database.dart';

// ─── قاعدة بيانات في الذاكرة للاختبار ───────────────────────────────────────
AppDatabase openTestDb() => AppDatabase.forTesting(NativeDatabase.memory());

void main() {
  late AppDatabase db;

  setUp(() => db = openTestDb());
  tearDown(() => db.close());

  // ──────────────────────────────────────────────────────────────────────────
  group('المنتجات (Products)', () {
    test('إدراج منتج وجلبه', () async {
      await db.insertProduct(
        ProductsCompanion(
          id: const Value('p1'),
          category: const Value('قهوة برازيلي'),
          type: const Value('حب'),
          createdAt: Value(DateTime.now().millisecondsSinceEpoch),
        ),
      );
      final all = await db.getAllProducts();
      expect(all.length, 1);
      expect(all.first.category, 'قهوة برازيلي');
    });

    test('جلب منتج بالـ id', () async {
      await db.insertProduct(
        ProductsCompanion(
          id: const Value('p2'),
          category: const Value('كولومبي'),
          type: const Value('مطحون'),
          createdAt: Value(DateTime.now().millisecondsSinceEpoch),
        ),
      );
      final p = await db.getProductById('p2');
      expect(p, isNotNull);
      expect(p!.type, 'مطحون');
    });

    test('حذف منتج', () async {
      await db.insertProduct(
        ProductsCompanion(
          id: const Value('p3'),
          category: const Value('اثيوبي'),
          type: const Value('حب'),
          createdAt: Value(DateTime.now().millisecondsSinceEpoch),
        ),
      );
      await db.deleteProduct('p3');
      final all = await db.getAllProducts();
      expect(all.where((p) => p.id == 'p3'), isEmpty);
    });
  });

  // ──────────────────────────────────────────────────────────────────────────
  group('الدفعات (Batches)', () {
    setUp(() async {
      await db.insertProduct(
        ProductsCompanion(
          id: const Value('prod1'),
          category: const Value('برازيلي'),
          type: const Value('حب'),
          createdAt: Value(DateTime.now().millisecondsSinceEpoch),
        ),
      );
    });

    test('إدراج دفعة وجلبها', () async {
      await db.insertBatch(
        const BatchesCompanion(
          id: Value('b1'),
          productId: Value('prod1'),
          blendRatio: Value(''),
          weightPerBag: Value(60.0),
          bagsPerCarton: Value(6),
          cartonsReceived: Value(10),
          cartonPurchasePrice: Value(600.0),
          cartonSalePrice: Value(720.0),
          bagSalePrice: Value(120.0),
          quantityReceived: Value(60.0),
          quantityRemaining: Value(60.0),
          entryDate: Value(1000),
          notes: Value(''),
        ),
      );
      final batches = await db.getBatchesForProduct('prod1');
      expect(batches.length, 1);
      expect(batches.first.bagSalePrice, 120.0);
    });

    test('الدفعات الفاعلة فقط (quantityRemaining > 0)', () async {
      await db.insertBatch(
        const BatchesCompanion(
          id: Value('bActive'),
          productId: Value('prod1'),
          blendRatio: Value(''),
          weightPerBag: Value(60.0),
          bagsPerCarton: Value(6),
          cartonsReceived: Value(5),
          cartonPurchasePrice: Value(600.0),
          cartonSalePrice: Value(720.0),
          bagSalePrice: Value(120.0),
          quantityReceived: Value(30.0),
          quantityRemaining: Value(10.0),
          entryDate: Value(1000),
          notes: Value(''),
        ),
      );
      await db.insertBatch(
        const BatchesCompanion(
          id: Value('bEmpty'),
          productId: Value('prod1'),
          blendRatio: Value(''),
          weightPerBag: Value(60.0),
          bagsPerCarton: Value(6),
          cartonsReceived: Value(5),
          cartonPurchasePrice: Value(600.0),
          cartonSalePrice: Value(720.0),
          bagSalePrice: Value(120.0),
          quantityReceived: Value(30.0),
          quantityRemaining: Value(0.0), // فارغة
          entryDate: Value(999),
          notes: Value(''),
        ),
      );
      final active = await db.getActiveBatchesForProduct('prod1');
      expect(active.length, 1);
      expect(active.first.id, 'bActive');
    });
  });

  // ──────────────────────────────────────────────────────────────────────────
  group('العملاء (Customers)', () {
    test('إنشاء عميل واسترجاعه', () async {
      final id = await db.insertNewCustomer(
        name: 'أحمد علي',
        phone: '0501234567',
      );
      final all = await db.getAllCustomers();
      expect(all.any((c) => c.id == id), isTrue);
      expect(all.firstWhere((c) => c.id == id).name, 'أحمد علي');
    });

    test('جلب عميل بالتليفون', () async {
      await db.insertNewCustomer(name: 'محمد سامي', phone: '0509999999');
      final c = await db.getCustomerByPhone('0509999999');
      expect(c, isNotNull);
      expect(c!.name, 'محمد سامي');
    });
  });

  // ──────────────────────────────────────────────────────────────────────────
  group('رصيد العميل (Balance)', () {
    late String customerId;

    setUp(() async {
      customerId = await db.insertNewCustomer(name: 'عميل اختبار', phone: '');
    });

    test('رصيد صفر بدون معاملات', () async {
      final bal = await db.getCustomerBalance(customerId);
      expect(bal, closeTo(0.0, 0.01));
    });

    test('رصيد موجب بعد بيع', () async {
      await db.insertExitOrder(
        ExitOrdersCompanion(
          id: const Value('ord1'),
          customerId: Value(customerId),
          orderDate: const Value(1000),
          totalAmount: const Value(1500.0),
          paidAmount: const Value(0.0),
          status: const Value('unpaid'),
        ),
      );
      final bal = await db.getCustomerBalance(customerId);
      expect(bal, closeTo(1500.0, 0.01));
    });

    test('رصيد يقل بعد دفعة', () async {
      await db.insertExitOrder(
        ExitOrdersCompanion(
          id: const Value('ord2'),
          customerId: Value(customerId),
          orderDate: const Value(1000),
          totalAmount: const Value(1000.0),
          paidAmount: const Value(0.0),
          status: const Value('unpaid'),
        ),
      );
      await db.insertPayment(
        CustomerPaymentsCompanion(
          id: const Value('pay1'),
          customerId: Value(customerId),
          amount: const Value(400.0),
          paymentDate: const Value(2000),
          notes: const Value(''),
        ),
      );
      final bal = await db.getCustomerBalance(customerId);
      expect(bal, closeTo(600.0, 0.01));
    });

    test('رصيد سالب (رصيد دائن) عند الدفع الزائد', () async {
      // createSaleOrder يُدرج ExitOrder + CustomerPayment تلقائياً
      // نحاكي ذلك يدوياً هنا
      await db.insertExitOrder(
        ExitOrdersCompanion(
          id: const Value('ord3'),
          customerId: Value(customerId),
          orderDate: const Value(1000),
          totalAmount: const Value(450.0),
          paidAmount: const Value(1000.0),
          status: const Value('paid'),
        ),
      );
      // في createSaleOrder: إذا paidAmount > 0 → يُدرج customerPayment أيضاً
      await db.insertPayment(
        CustomerPaymentsCompanion(
          id: const Value('pay_ord3'),
          customerId: Value(customerId),
          amount: const Value(1000.0),
          paymentDate: const Value(1000),
          notes: const Value('دفعة مع أمر بيع'),
        ),
      );
      final bal = await db.getCustomerBalance(customerId);
      // balance = totalSales(450) - customerPayments(1000) = -550
      expect(bal, closeTo(-550.0, 0.01));
    });
  });

  // ──────────────────────────────────────────────────────────────────────────
  group('إجمالي المخزون (Stock)', () {
    late String productId;

    setUp(() async {
      await db.insertProduct(
        ProductsCompanion(
          id: const Value('stockProd'),
          category: const Value('برازيلي'),
          type: const Value('حب'),
          createdAt: Value(DateTime.now().millisecondsSinceEpoch),
        ),
      );
      productId = 'stockProd';
    });

    test('مخزون صفر بدون دفعات', () async {
      final stock = await db.getTotalStock(productId);
      expect(stock, 0);
    });

    test('مخزون يُجمع من دفعتين', () async {
      await db.insertBatch(
        BatchesCompanion(
          id: const Value('sb1'),
          productId: Value(productId),
          blendRatio: const Value(''),
          weightPerBag: const Value(60.0),
          bagsPerCarton: const Value(6),
          cartonsReceived: const Value(5),
          cartonPurchasePrice: const Value(600.0),
          cartonSalePrice: const Value(720.0),
          bagSalePrice: const Value(120.0),
          quantityReceived: const Value(30.0),
          quantityRemaining: const Value(30.0),
          entryDate: const Value(1000),
          notes: const Value(''),
        ),
      );
      await db.insertBatch(
        BatchesCompanion(
          id: const Value('sb2'),
          productId: Value(productId),
          blendRatio: const Value(''),
          weightPerBag: const Value(60.0),
          bagsPerCarton: const Value(6),
          cartonsReceived: const Value(5),
          cartonPurchasePrice: const Value(600.0),
          cartonSalePrice: const Value(720.0),
          bagSalePrice: const Value(120.0),
          quantityReceived: const Value(20.0),
          quantityRemaining: const Value(20.0),
          entryDate: const Value(2000),
          notes: const Value(''),
        ),
      );
      final stock = await db.getTotalStock(productId);
      expect(stock, 50);
    });
  });

  // ──────────────────────────────────────────────────────────────────────────
  group('استعادة المخزون عند حذف/تعديل أمر بيع', () {
    late String customerId;

    setUp(() async {
      customerId = await db.insertNewCustomer(name: 'عميل كرتونات', phone: '');
      await db.insertProduct(
        ProductsCompanion(
          id: const Value('cartonProd'),
          category: const Value('برازيلي'),
          type: const Value('حب'),
          createdAt: Value(DateTime.now().millisecondsSinceEpoch),
        ),
      );
      await db.insertBatch(
        const BatchesCompanion(
          id: Value('cb1'),
          productId: Value('cartonProd'),
          blendRatio: Value(''),
          weightPerBag: Value(60.0),
          bagsPerCarton: Value(10),
          cartonsReceived: Value(5),
          cartonPurchasePrice: Value(600.0),
          cartonSalePrice: Value(720.0),
          bagSalePrice: Value(120.0),
          quantityReceived: Value(50.0),
          quantityRemaining: Value(50.0),
          entryDate: Value(1000),
          notes: Value(''),
        ),
      );
    });

    test('حذف أمر بيع بالكرتونة يستعيد المخزون بالأكياس', () async {
      // بيع 2 كرتونة × 10 أكياس = 20 كيسًا
      final order = await db.createSaleOrder(
        customerId: customerId,
        lineItems: [
          (
            productId: 'cartonProd',
            blendRatio: '',
            weightPerBag: 60.0,
            bagsPerCarton: 10,
            quantity: 2,
            unitType: 'carton',
          ),
        ],
        paidAmount: 0,
      );

      var batch = await db.getBatchById('cb1');
      expect(batch!.quantityRemaining, closeTo(30.0, 0.01));

      await db.deleteExitOrderWithRestore(order.orderId);

      batch = await db.getBatchById('cb1');
      // يجب أن تُستعاد 20 كيسًا (وليس 2 كرتونة فقط)
      expect(batch!.quantityRemaining, closeTo(50.0, 0.01));
    });

    test('المعرّفات المولّدة فريدة حتى داخل نفس الحلقة', () async {
      // دفعة كبيرة تكفي كل الأوامر في هذا الاختبار
      await db.insertBatch(
        const BatchesCompanion(
          id: Value('cb-big'),
          productId: Value('cartonProd'),
          blendRatio: Value(''),
          weightPerBag: Value(60.0),
          bagsPerCarton: Value(10),
          cartonsReceived: Value(500),
          cartonPurchasePrice: Value(600.0),
          cartonSalePrice: Value(720.0),
          bagSalePrice: Value(120.0),
          quantityReceived: Value(500.0),
          quantityRemaining: Value(500.0),
          entryDate: Value(1001),
          notes: Value(''),
        ),
      );
      final futures = <Future<String>>[
        for (var i = 0; i < 200; i++)
          db
              .createSaleOrder(
                customerId: customerId,
                lineItems: [
                  (
                    productId: 'cartonProd',
                    blendRatio: '',
                    weightPerBag: 60.0,
                    bagsPerCarton: 10,
                    quantity: 1,
                    unitType: 'bag',
                  ),
                ],
                paidAmount: 0,
              )
              .then((r) => r.orderId),
      ];
      final results = await Future.wait(futures);
      expect(results.toSet().length, results.length);
    });
  });
}
