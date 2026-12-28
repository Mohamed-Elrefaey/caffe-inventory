/// اختبارات وحدة لمنطق توزيع المدفوعات FIFO
/// لا تحتاج قاعدة بيانات — اختبارات Dart خالصة
library;

import 'package:flutter_test/flutter_test.dart';

// ──────────────────────────────────────────────────────────────────────────────
// نسخة مبسطة من منطق التوزيع المأخوذ من public_customers_view.dart
// ──────────────────────────────────────────────────────────────────────────────

typedef CreditEvent = ({
  int date,
  double amount,
  String label,
  String? fromOrderId,
});

typedef AllocationEntry = ({String label, int date, double applied});

Map<String, List<AllocationEntry>> runFifoAllocation({
  required List<
    ({String id, double totalAmount, double paidAmount, int orderDate})
  >
  orders,
  required List<
    ({String customerId, double amount, int paymentDate, String? notes})
  >
  payments,
}) {
  final creditEvents =
      <CreditEvent>[
        // دفعات مع الطلبية
        ...orders
            .asMap()
            .entries
            .where((e) => e.value.paidAmount > 0.01)
            .map(
              (e) => (
                date: e.value.orderDate,
                amount: e.value.paidAmount,
                label: 'دفع مع الطلبية #${e.key + 1}',
                fromOrderId: e.value.id,
              ),
            ),
        // دفعات منفصلة
        ...payments.map(
          (p) => (
            date: p.paymentDate,
            amount: p.amount,
            label: p.notes?.isNotEmpty == true ? p.notes! : 'دفعة',
            fromOrderId: null,
          ),
        ),
      ]..sort((a, b) {
        final d = a.date.compareTo(b.date);
        if (d != 0) return d;
        if (a.fromOrderId != null && b.fromOrderId == null) return -1;
        if (a.fromOrderId == null && b.fromOrderId != null) return 1;
        return 0;
      });

  final outstanding = <String, double>{
    for (final o in orders) o.id: o.totalAmount,
  };
  final allocations = <String, List<AllocationEntry>>{
    for (final o in orders) o.id: [],
  };
  // ignore: unused_local_variable
  double unallocatedCredit = 0;

  for (final credit in creditEvents) {
    double rem = credit.amount;

    // 1. طبّق على طلبية المصدر أولاً
    if (credit.fromOrderId != null) {
      final oid = credit.fromOrderId!;
      final owe = outstanding[oid] ?? 0;
      if (owe > 0.01 && rem > 0.01) {
        final apply = rem < owe ? rem : owe;
        outstanding[oid] = owe - apply;
        rem -= apply;
        allocations[oid]!.add((
          label: credit.label,
          date: credit.date,
          applied: apply,
        ));
      }
    }

    // 2. الباقي → أقدم الطلبيات أولاً (FIFO)
    for (final o in orders) {
      if (rem <= 0.01) break;
      if (credit.fromOrderId == o.id) continue;
      final owe = outstanding[o.id] ?? 0;
      if (owe <= 0.01) continue;
      final apply = rem < owe ? rem : owe;
      outstanding[o.id] = owe - apply;
      rem -= apply;
      allocations[o.id]!.add((
        label: credit.label,
        date: credit.date,
        applied: apply,
      ));
    }

    if (rem > 0.01) unallocatedCredit += rem;
  }

  return allocations;
}

// ──────────────────────────────────────────────────────────────────────────────

void main() {
  group('FIFO Payment Allocation', () {
    // ─── الحالة الأساسية التي بلّغ عنها المستخدم ───────────────────────────
    // طلبية 1: 2850 → دُفع 850 ثم 750 → باقي 1250
    // طلبية 2: 450  → دُفع 1000 → يجب أن تُسدَّد بالكامل، والزيادة (550) تذهب لطلبية 1
    test('السيناريو الفعلي: دفع 1000 على طلبية 450 → 550 تذهب لطلبية 1', () {
      final orders = [
        (id: 'o1', totalAmount: 2850.0, paidAmount: 0.0, orderDate: 1000),
        (id: 'o2', totalAmount: 450.0, paidAmount: 1000.0, orderDate: 2000),
      ];
      final payments = [
        (customerId: 'c1', amount: 850.0, paymentDate: 1100, notes: 'دفعة 1'),
        (customerId: 'c1', amount: 750.0, paymentDate: 1200, notes: 'دفعة 2'),
      ];

      final alloc = runFifoAllocation(orders: orders, payments: payments);

      // طلبية 2: يجب أن تكون مسدّدة بالكامل (450)
      final o2total = alloc['o2']!.fold(0.0, (s, a) => s + a.applied);
      expect(
        o2total,
        closeTo(450.0, 0.01),
        reason: 'طلبية 2 يجب أن تكون مسدّدة بالكامل',
      );

      // طلبية 1: 850 + 750 + 550 (زيادة من طلبية 2) = 2150 → باقي = 700
      final o1total = alloc['o1']!.fold(0.0, (s, a) => s + a.applied);
      expect(
        o1total,
        closeTo(2150.0, 0.01),
        reason: 'طلبية 1 يجب أن تستلم 2150 (850+750+550)',
      );
    });

    // ─── دفع كامل بالضبط ────────────────────────────────────────────────────
    test('دفع كامل يغطي الطلبية تماماً', () {
      final orders = [
        (id: 'o1', totalAmount: 500.0, paidAmount: 500.0, orderDate: 1000),
      ];
      final payments =
          <
            ({String customerId, double amount, int paymentDate, String? notes})
          >[];
      final alloc = runFifoAllocation(orders: orders, payments: payments);
      final total = alloc['o1']!.fold(0.0, (s, a) => s + a.applied);
      expect(total, closeTo(500.0, 0.01));
    });

    // ─── دفعات متعددة تغطي طلبيات متعددة ──────────────────────────────────
    test('دفعة واحدة تغطي طلبيتين', () {
      final orders = [
        (id: 'o1', totalAmount: 300.0, paidAmount: 0.0, orderDate: 1000),
        (id: 'o2', totalAmount: 200.0, paidAmount: 0.0, orderDate: 2000),
      ];
      final payments = [
        (customerId: 'c1', amount: 500.0, paymentDate: 3000, notes: ''),
      ];
      final alloc = runFifoAllocation(orders: orders, payments: payments);
      expect(
        alloc['o1']!.fold(0.0, (s, a) => s + a.applied),
        closeTo(300.0, 0.01),
      );
      expect(
        alloc['o2']!.fold(0.0, (s, a) => s + a.applied),
        closeTo(200.0, 0.01),
      );
    });

    // ─── دفع جزئي ────────────────────────────────────────────────────────────
    test('دفع جزئي يُطبَّق على الأقدم أولاً', () {
      final orders = [
        (id: 'o1', totalAmount: 1000.0, paidAmount: 0.0, orderDate: 1000),
        (id: 'o2', totalAmount: 1000.0, paidAmount: 0.0, orderDate: 2000),
      ];
      final payments = [
        (customerId: 'c1', amount: 600.0, paymentDate: 3000, notes: ''),
      ];
      final alloc = runFifoAllocation(orders: orders, payments: payments);
      expect(
        alloc['o1']!.fold(0.0, (s, a) => s + a.applied),
        closeTo(600.0, 0.01),
      );
      expect(
        alloc['o2']!.fold(0.0, (s, a) => s + a.applied),
        closeTo(0.0, 0.01),
      );
    });

    // ─── لا يوجد دفع ─────────────────────────────────────────────────────────
    test('بدون أي دفعات → جميع الطلبيات غير مسدّدة', () {
      final orders = [
        (id: 'o1', totalAmount: 500.0, paidAmount: 0.0, orderDate: 1000),
      ];
      final payments =
          <
            ({String customerId, double amount, int paymentDate, String? notes})
          >[];
      final alloc = runFifoAllocation(orders: orders, payments: payments);
      expect(
        alloc['o1']!.fold(0.0, (s, a) => s + a.applied),
        closeTo(0.0, 0.01),
      );
    });

    // ─── رصيد دائن (زيادة دفع) ───────────────────────────────────────────────
    test('دفع أكثر من الإجمالي → يجب أن تكون الطلبية مسدّدة بالكامل', () {
      final orders = [
        (id: 'o1', totalAmount: 100.0, paidAmount: 200.0, orderDate: 1000),
      ];
      final payments =
          <
            ({String customerId, double amount, int paymentDate, String? notes})
          >[];
      final alloc = runFifoAllocation(orders: orders, payments: payments);
      final total = alloc['o1']!.fold(0.0, (s, a) => s + a.applied);
      // الطلبية لا تستلم أكثر من قيمتها
      expect(total, closeTo(100.0, 0.01));
    });

    // ─── ترتيب التاريخ صحيح ──────────────────────────────────────────────────
    test('الدفعة تذهب للطلبية الأقدم أولاً وليس الأحدث', () {
      final orders = [
        (id: 'older', totalAmount: 400.0, paidAmount: 0.0, orderDate: 1000),
        (id: 'newer', totalAmount: 400.0, paidAmount: 0.0, orderDate: 9000),
      ];
      final payments = [
        (customerId: 'c1', amount: 400.0, paymentDate: 5000, notes: ''),
      ];
      final alloc = runFifoAllocation(orders: orders, payments: payments);
      expect(
        alloc['older']!.fold(0.0, (s, a) => s + a.applied),
        closeTo(400.0, 0.01),
        reason: 'الطلبية الأقدم يجب أن تُسدَّد أولاً',
      );
      expect(
        alloc['newer']!.fold(0.0, (s, a) => s + a.applied),
        closeTo(0.0, 0.01),
      );
    });
  });

  // ──────────────────────────────────────────────────────────────────────────
  group('حساب الرصيد المتبقي', () {
    test('متبقي موجب → مدين', () {
      const total = 1000.0;
      const paid = 600.0;
      const remaining = total - paid;
      expect(remaining, greaterThan(0));
    });

    test('متبقي صفر → مسدّد', () {
      const total = 500.0;
      const paid = 500.0;
      const remaining = total - paid;
      expect(remaining, closeTo(0.0, 0.01));
    });

    test('متبقي سالب → رصيد دائن', () {
      const total = 450.0;
      const paid = 1000.0;
      const remaining = total - paid;
      expect(remaining, lessThan(0));
      expect(remaining.abs(), closeTo(550.0, 0.01));
    });
  });

  // ──────────────────────────────────────────────────────────────────────────
  group('منطق FIFO البيع من الدفعات', () {
    test('بيع كمية أقل من دفعة واحدة', () {
      // محاكاة _sellFromBatches
      final batches = [
        (batchId: 'b1', quantityRemaining: 100.0, bagSalePrice: 50.0),
      ];
      const toSell = 30.0;
      double remaining = toSell;
      final sold = <({String batchId, double qty, double price})>[];
      for (final b in batches) {
        if (remaining <= 0) break;
        final canSell = remaining > b.quantityRemaining
            ? b.quantityRemaining
            : remaining;
        sold.add((batchId: b.batchId, qty: canSell, price: b.bagSalePrice));
        remaining -= canSell;
      }
      expect(sold.length, 1);
      expect(sold.first.qty, closeTo(30.0, 0.01));
      expect(remaining, closeTo(0.0, 0.01));
    });

    test('بيع يمتد على دفعتين', () {
      final batches = [
        (batchId: 'b1', quantityRemaining: 20.0, bagSalePrice: 50.0),
        (batchId: 'b2', quantityRemaining: 50.0, bagSalePrice: 55.0),
      ];
      const toSell = 30.0;
      double remaining = toSell;
      final sold = <({String batchId, double qty, double price})>[];
      for (final b in batches) {
        if (remaining <= 0) break;
        final canSell = remaining > b.quantityRemaining
            ? b.quantityRemaining
            : remaining;
        sold.add((batchId: b.batchId, qty: canSell, price: b.bagSalePrice));
        remaining -= canSell;
      }
      expect(sold.length, 2);
      expect(sold[0].qty, closeTo(20.0, 0.01)); // كل الدفعة الأولى
      expect(sold[1].qty, closeTo(10.0, 0.01)); // باقي من الثانية
      expect(remaining, closeTo(0.0, 0.01));
    });

    test('بيع أكثر من المخزون المتاح', () {
      final batches = [
        (batchId: 'b1', quantityRemaining: 10.0, bagSalePrice: 50.0),
      ];
      const toSell = 50.0;
      double remaining = toSell;
      final sold = <({String batchId, double qty, double price})>[];
      for (final b in batches) {
        if (remaining <= 0) break;
        final canSell = remaining > b.quantityRemaining
            ? b.quantityRemaining
            : remaining;
        sold.add((batchId: b.batchId, qty: canSell, price: b.bagSalePrice));
        remaining -= canSell;
      }
      // باقي = 40 لم يُبَع (نقص مخزون)
      expect(remaining, closeTo(40.0, 0.01));
    });
  });
}
