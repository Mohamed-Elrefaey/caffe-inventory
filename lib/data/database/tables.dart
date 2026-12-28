import 'package:drift/drift.dart';

/// المنتج = الصنف + النوع (حب/مطحون) — أساسيان.
/// النسبة ووزن الكيس وحجم التعبئة بتتحدد في الدفعة (أمر الشراء).
class Products extends Table {
  TextColumn get id => text()();
  TextColumn get category => text()(); // الصنف: قهوة كولومبي، برازيلي...
  TextColumn get type => text()(); // النوع: حب أو مطحون (أساسي)
  IntColumn get createdAt => integer()();

  @override
  Set<Column> get primaryKey => {id};
}

/// الدفعة = المواصفات التفصيلية (نسبة، وزن، سعر) + الكمية
class Batches extends Table {
  TextColumn get id => text()();
  TextColumn get productId => text().references(Products, #id)();
  TextColumn get blendRatio =>
      text().withDefault(const Constant(''))(); // النسبة (اختياري)
  RealColumn get weightPerBag => real()(); // وزن الكيس (كجم)
  IntColumn get bagsPerCarton => integer()(); // عدد الأكياس في الكرتونة
  IntColumn get cartonsReceived => integer()(); // عدد الكراتين المستلمة
  RealColumn get cartonPurchasePrice => real()(); // سعر شراء الكرتونة
  RealColumn get cartonSalePrice => real()(); // سعر بيع الكرتونة
  RealColumn get bagSalePrice => real()(); // سعر بيع الكيس
  RealColumn get quantityReceived =>
      real()(); // إجمالي الوحدات (أكياس/شكاير/كراتين صغيرة)
  RealColumn get quantityRemaining => real()();
  IntColumn get entryDate => integer()();
  TextColumn get notes => text().withDefault(const Constant(''))();

  @override
  Set<Column> get primaryKey => {id};
}

class Customers extends Table {
  TextColumn get id => text()();
  TextColumn get name => text()();
  TextColumn get phone => text().withDefault(const Constant(''))();
  TextColumn get address => text().withDefault(const Constant(''))();
  TextColumn get notes => text().withDefault(const Constant(''))();
  IntColumn get createdAt => integer()();

  @override
  Set<Column> get primaryKey => {id};
}

class ExitOrders extends Table {
  TextColumn get id => text()();
  TextColumn get customerId => text().references(Customers, #id)();
  IntColumn get orderDate => integer()();
  RealColumn get totalAmount => real()();
  RealColumn get paidAmount => real().withDefault(const Constant(0.0))();
  TextColumn get status => text().withDefault(const Constant('unpaid'))();

  /// نوع الخصم: 'none' | 'amount' | 'percent'
  TextColumn get discountType => text().withDefault(const Constant('none'))();

  /// قيمة الخصم (جنيه مطلق أو نسبة مئوية حسب discountType)
  RealColumn get discountAmount => real().withDefault(const Constant(0.0))();

  @override
  Set<Column> get primaryKey => {id};
}

class ExitOrderItems extends Table {
  TextColumn get id => text()();
  TextColumn get exitOrderId => text().references(ExitOrders, #id)();
  TextColumn get productId => text().references(Products, #id)();
  TextColumn get batchId => text().references(Batches, #id)();
  TextColumn get unitType => text()(); // bag, carton
  RealColumn get quantity => real()();
  RealColumn get unitPrice => real()();
  RealColumn get lineTotal => real()();

  @override
  Set<Column> get primaryKey => {id};
}

class CustomerPayments extends Table {
  TextColumn get id => text()();
  TextColumn get customerId => text().references(Customers, #id)();
  RealColumn get amount => real()();
  IntColumn get paymentDate => integer()();
  TextColumn get notes => text().withDefault(const Constant(''))();

  /// إذا نشأت الدفعة تلقائياً مع أمر بيع → يُخزَّن id الأمر هنا (nullable)
  TextColumn get exitOrderId => text().nullable()();

  @override
  Set<Column> get primaryKey => {id};
}
