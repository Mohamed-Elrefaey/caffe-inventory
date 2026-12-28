/// MVVM — View for Sales (أوامر البيع)
///
/// This widget is a pure View: it displays state from [salesViewModelProvider]
/// and calls ViewModel methods for mutations. No direct DB access here.
library;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/app_colors.dart';
import '../../core/neo_theme.dart';
import '../../core/providers.dart';
import '../../core/utils.dart';
import '../../data/database/app_database.dart';
import '../shared/widgets.dart';
import 'sales_viewmodel.dart';

// ─── Screen ──────────────────────────────────────────────────────────────────

class SalesScreen extends ConsumerWidget {
  const SalesScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final ordersAsync = ref.watch(salesViewModelProvider);
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final neo = NeoTheme(isDark);

    return AppScreenLayout(
      title: 'أوامر البيع',
      neo: neo,
      countLabel: ordersAsync.maybeWhen(
        data: (orders) => '${orders.length} طلب',
        orElse: () => null,
      ),
      floatingActionButton: _SaleFab(
        neo: neo,
        onTap: () => showSaleDialog(context, ref),
      ),
      body: ordersAsync.when(
        loading: () => const AppLoading(),
        error: (e, _) => Center(
          child: Text('خطأ: $e', style: TextStyle(color: neo.text)),
        ),
        data: (orders) {
          if (orders.isEmpty) {
            return AppEmptyState(
              icon: Icons.shopping_bag_outlined,
              title: 'لا توجد أوامر بيع بعد.',
              subtitle: 'اضغط الزر لإنشاء أمر بيع جديد',
              neo: neo,
            );
          }
          return ListView.builder(
            padding: const EdgeInsets.all(16),
            itemCount: orders.length,
            itemBuilder: (context, i) {
              final order = orders[i];
              return _OrderCard(order: order);
            },
          );
        },
      ),
    );
  }

  // ── Dialogs ───────────────────────────────────────────────────────────────

  static Future<void> showSaleDialog(
    BuildContext context,
    WidgetRef ref,
  ) async {
    final vm = ref.read(salesViewModelProvider.notifier);
    final db = ref.read(databaseProvider);
    // 0 = عميل موجود، 1 = عميل جديد، 2 = بيع نقدي بدون عميل
    int customerMode = 0;
    String? selectedCustomerId;
    double? customerBalance;
    final newNameCtrl = TextEditingController();
    final newPhoneCtrl = TextEditingController();
    final paidCtrl = TextEditingController(text: '0');
    final discountCtrl = TextEditingController(text: '0');
    String discountType = 'none'; // 'none' | 'amount' | 'percent'
    final lineItems = <SaleLineDisplayItem>[];

    await showDialog(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setState) {
          // Live computations
          final isCashSale = customerMode == 2;
          final subtotal = lineItems.fold<double>(
            0,
            (s, i) => s + i.estimatedLineTotal,
          );
          final discountVal = parseNum(discountCtrl.text) ?? 0;
          final discountActual = discountType == 'percent'
              ? subtotal * discountVal / 100
              : discountType == 'amount'
              ? discountVal.clamp(0.0, subtotal)
              : 0.0;
          final grandTotal = subtotal - discountActual;
          final paidNow = parseNum(paidCtrl.text) ?? 0;
          final creditApplied =
              (!isCashSale &&
                  customerBalance != null &&
                  customerBalance! < -0.01)
              ? (customerBalance!.abs()).clamp(
                  0.0,
                  grandTotal > 0 ? grandTotal : double.maxFinite,
                )
              : 0.0;
          final effectivePaid = paidNow + creditApplied;
          final remaining = grandTotal - effectivePaid;

          return AlertDialog(
            title: const Text('أمر بيع جديد'),
            content: SizedBox(
              width: 600,
              child: SingleChildScrollView(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    // ── Customer selector ──────────────────────────────────
                    Row(
                      children: [
                        const Text(
                          'العميل:',
                          style: TextStyle(
                            fontWeight: FontWeight.bold,
                            fontSize: 15,
                          ),
                        ),
                        const Spacer(),
                        SegmentedButton<int>(
                          segments: const [
                            ButtonSegment(
                              value: 0,
                              label: Text('موجود'),
                              icon: Icon(Icons.person, size: 14),
                            ),
                            ButtonSegment(
                              value: 1,
                              label: Text('جديد'),
                              icon: Icon(Icons.person_add, size: 14),
                            ),
                            ButtonSegment(
                              value: 2,
                              label: Text('نقدي'),
                              icon: Icon(Icons.payments, size: 14),
                            ),
                          ],
                          selected: {customerMode},
                          onSelectionChanged: (v) => setState(() {
                            customerMode = v.first;
                            selectedCustomerId = null;
                            customerBalance = null;
                          }),
                        ),
                      ],
                    ),
                    const SizedBox(height: 8),
                    // بيع نقدي — بدون عميل
                    if (customerMode == 2)
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 12,
                          vertical: 8,
                        ),
                        decoration: BoxDecoration(
                          color: Colors.blue.withAlpha(20),
                          borderRadius: BorderRadius.circular(8),
                          border: Border.all(color: Colors.blue.withAlpha(60)),
                        ),
                        child: const Row(
                          children: [
                            Icon(
                              Icons.info_outline,
                              size: 16,
                              color: Colors.blue,
                            ),
                            SizedBox(width: 8),
                            Expanded(
                              child: Text(
                                'بيع نقدي — سيُسجَّل تحت حساب "زبون عابر"',
                                style: TextStyle(
                                  fontSize: 13,
                                  color: Colors.blue,
                                ),
                              ),
                            ),
                          ],
                        ),
                      )
                    else if (customerMode == 0)
                      FutureBuilder<List<Customer>>(
                        future: vm.getAllCustomers(),
                        builder: (_, snap) {
                          final list = snap.data ?? [];
                          if (list.isEmpty) {
                            return const Padding(
                              padding: EdgeInsets.all(8),
                              child: Text(
                                'لا يوجد عملاء. اختر "عميل جديد".',
                                style: TextStyle(color: Colors.orange),
                              ),
                            );
                          }
                          return Autocomplete<Customer>(
                            displayStringForOption: (c) =>
                                '${c.name}${c.phone.isNotEmpty ? ' (${c.phone})' : ''}',
                            optionsBuilder: (tv) {
                              final q = tv.text.toLowerCase();
                              if (q.isEmpty) return list;
                              return list.where(
                                (c) =>
                                    c.name.toLowerCase().contains(q) ||
                                    c.phone.contains(q),
                              );
                            },
                            onSelected: (c) async {
                              final bal = await db.getCustomerBalance(c.id);
                              setState(() {
                                selectedCustomerId = c.id;
                                customerBalance = bal;
                              });
                            },
                            fieldViewBuilder: (_, tc, fn, onSubmit) =>
                                TextField(
                                  controller: tc,
                                  focusNode: fn,
                                  decoration: const InputDecoration(
                                    labelText: 'ابحث بالاسم أو رقم التليفون',
                                    prefixIcon: Icon(Icons.search),
                                  ),
                                ),
                          );
                        },
                      )
                    else if (customerMode == 1) ...[
                      TextField(
                        controller: newNameCtrl,
                        decoration: const InputDecoration(
                          labelText: 'اسم العميل *',
                          prefixIcon: Icon(Icons.person),
                        ),
                      ),
                      const SizedBox(height: 8),
                      TextField(
                        controller: newPhoneCtrl,
                        keyboardType: TextInputType.phone,
                        decoration: const InputDecoration(
                          labelText: 'رقم التليفون *',
                          prefixIcon: Icon(Icons.phone),
                        ),
                      ),
                    ],

                    // ── Customer balance widget ────────────────────────────
                    if (customerBalance != null) ...[
                      const SizedBox(height: 8),
                      Builder(
                        builder: (bCtx) {
                          final isDarkL =
                              Theme.of(bCtx).brightness == Brightness.dark;
                          final neoL = NeoTheme(isDarkL);
                          final hasDebt = customerBalance! > 0.01;
                          final hasCredit = customerBalance! < -0.01;
                          final balColor = hasDebt
                              ? AppColors.danger
                              : hasCredit
                              ? AppColors.success
                              : AppColors.info;
                          final balLabel = hasDebt
                              ? 'عليه رصيد سابق: ${formatCurrency(customerBalance!)}'
                              : hasCredit
                              ? 'له رصيد دائن: ${formatCurrency(customerBalance!.abs())}'
                              : 'حساب صفر ✓';
                          final balIcon = hasDebt
                              ? Icons.arrow_upward
                              : hasCredit
                              ? Icons.arrow_downward
                              : Icons.check_circle;
                          return NeoBox(
                            neo: neoL,
                            inset: true,
                            padding: const EdgeInsets.symmetric(
                              horizontal: 12,
                              vertical: 8,
                            ),
                            radius: 8,
                            child: Row(
                              children: [
                                Icon(balIcon, color: balColor, size: 16),
                                const SizedBox(width: 8),
                                Text(
                                  balLabel,
                                  style: TextStyle(
                                    fontSize: 13,
                                    fontWeight: FontWeight.bold,
                                    color: balColor,
                                  ),
                                ),
                                if (hasCredit) ...[
                                  const Spacer(),
                                  Text(
                                    '(يُقلل من المستحق)',
                                    style: TextStyle(
                                      fontSize: 11,
                                      color: neoL.textSub,
                                    ),
                                  ),
                                ],
                              ],
                            ),
                          );
                        },
                      ),
                    ],

                    // ── Line items ────────────────────────────────────────
                    const SizedBox(height: 16),
                    const Divider(),
                    Row(
                      children: [
                        const Text(
                          'عناصر الطلب:',
                          style: TextStyle(fontWeight: FontWeight.bold),
                        ),
                        const Spacer(),
                        TextButton.icon(
                          onPressed: () =>
                              _addLineItem(context, ref, setState, lineItems),
                          icon: const Icon(Icons.add),
                          label: const Text('إضافة عنصر'),
                        ),
                      ],
                    ),
                    _buildLineItemsList(lineItems, setState, context, ref),

                    // ── Discount ──────────────────────────────────────────
                    const Divider(),
                    Row(
                      children: [
                        const Text(
                          'خصم:',
                          style: TextStyle(fontWeight: FontWeight.bold),
                        ),
                        const Spacer(),
                        SegmentedButton<String>(
                          segments: const [
                            ButtonSegment(value: 'none', label: Text('بدون')),
                            ButtonSegment(value: 'amount', label: Text('جنيه')),
                            ButtonSegment(value: 'percent', label: Text('%')),
                          ],
                          selected: {discountType},
                          onSelectionChanged: (v) => setState(() {
                            discountType = v.first;
                            discountCtrl.text = '0';
                          }),
                          style: const ButtonStyle(
                            visualDensity: VisualDensity(
                              horizontal: -2,
                              vertical: -2,
                            ),
                          ),
                        ),
                      ],
                    ),
                    if (discountType != 'none') ...[
                      const SizedBox(height: 8),
                      TextField(
                        controller: discountCtrl,
                        keyboardType: TextInputType.number,
                        onChanged: (_) => setState(() {}),
                        decoration: InputDecoration(
                          labelText: discountType == 'percent'
                              ? 'نسبة الخصم (%)'
                              : 'مبلغ الخصم (جنيه)',
                          prefixIcon: Icon(
                            discountType == 'percent'
                                ? Icons.percent
                                : Icons.money_off,
                          ),
                          hintText: discountType == 'percent'
                              ? 'مثال: 10'
                              : 'مثال: 50',
                        ),
                      ),
                    ],

                    // ── Payment ───────────────────────────────────────────
                    const Divider(),
                    TextField(
                      controller: paidCtrl,
                      keyboardType: TextInputType.number,
                      onChanged: (_) => setState(() {}),
                      decoration: const InputDecoration(
                        labelText: 'المبلغ المدفوع الآن',
                        prefixIcon: Icon(Icons.payments),
                        hintText: '0 = آجل بالكامل',
                      ),
                    ),

                    // ── Live payment summary ──────────────────────────────
                    if (subtotal > 0 || paidNow > 0) ...[
                      const SizedBox(height: 10),
                      Builder(
                        builder: (bCtx) {
                          final isDarkL =
                              Theme.of(bCtx).brightness == Brightness.dark;
                          final neoL = NeoTheme(isDarkL);
                          return NeoBox(
                            neo: neoL,
                            inset: true,
                            padding: const EdgeInsets.all(12),
                            radius: 10,
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.stretch,
                              children: [
                                _summaryRow(
                                  'قبل الخصم',
                                  formatCurrency(subtotal),
                                  AppColors.coffee,
                                  neoL,
                                ),
                                if (discountActual > 0) ...[
                                  const SizedBox(height: 6),
                                  _summaryRow(
                                    discountType == 'percent'
                                        ? 'خصم ${discountVal.toStringAsFixed(1)}%'
                                        : 'خصم (جنيه)',
                                    '− ${formatCurrency(discountActual)}',
                                    AppColors.warning,
                                    neoL,
                                  ),
                                ],
                                const SizedBox(height: 6),
                                _summaryRow(
                                  'الإجمالي بعد الخصم',
                                  formatCurrency(grandTotal),
                                  AppColors.coffee,
                                  neoL,
                                ),
                                const SizedBox(height: 6),
                                if (creditApplied > 0) ...[
                                  _summaryRow(
                                    'رصيد دائن مخصوم',
                                    '− ${formatCurrency(creditApplied)}',
                                    AppColors.success,
                                    neoL,
                                  ),
                                  const SizedBox(height: 6),
                                ],
                                _summaryRow(
                                  'المدفوع نقداً الآن',
                                  formatCurrency(paidNow),
                                  AppColors.info,
                                  neoL,
                                ),
                                const SizedBox(height: 6),
                                Container(height: 1, color: neoL.divider),
                                const SizedBox(height: 6),
                                _summaryRow(
                                  remaining > 0.01
                                      ? 'المتبقي (آجل)'
                                      : remaining < -0.01
                                      ? 'زيادة في الدفع'
                                      : 'مسدد بالكامل ✓',
                                  formatCurrency(remaining.abs()),
                                  remaining > 0.01
                                      ? AppColors.danger
                                      : remaining < -0.01
                                      ? AppColors.warning
                                      : AppColors.success,
                                  neoL,
                                  bold: true,
                                ),
                              ],
                            ),
                          );
                        },
                      ),
                    ],
                  ],
                ),
              ),
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(ctx),
                child: const Text('إلغاء'),
              ),
              ElevatedButton.icon(
                icon: const Icon(Icons.check),
                label: const Text('تأكيد البيع'),
                onPressed: () async {
                  // Validation
                  String customerId;
                  if (customerMode == 2) {
                    // بيع نقدي — استخدم "زبون عابر" (أنشئه إن لم يكن موجوداً)
                    customerId = await db.getOrCreateWalkInCustomer();
                  } else if (customerMode == 1) {
                    if (newNameCtrl.text.trim().isEmpty ||
                        newPhoneCtrl.text.trim().isEmpty) {
                      if (context.mounted) {
                        context.showError('الاسم ورقم التليفون مطلوبان');
                      }
                      return;
                    }
                    final existing = await vm.getCustomerByPhone(
                      newPhoneCtrl.text.trim(),
                    );
                    if (existing != null) {
                      if (context.mounted) {
                        context.showError(
                          'رقم التليفون مستخدم بالفعل: ${existing.name}',
                        );
                      }
                      return;
                    }
                    customerId = await vm.insertNewCustomer(
                      name: newNameCtrl.text.trim(),
                      phone: newPhoneCtrl.text.trim(),
                    );
                  } else {
                    if (selectedCustomerId == null) {
                      if (context.mounted) {
                        context.showError('اختر عميلاً أولاً');
                      }
                      return;
                    }
                    customerId = selectedCustomerId!;
                  }
                  if (lineItems.isEmpty) {
                    if (context.mounted) {
                      context.showError('أضف عنصراً واحداً على الأقل');
                    }
                    return;
                  }
                  try {
                    // NOTE: credit (الرصيد الدائن) موجود أصلاً في customer_payments
                    // وبيُحسب تلقائياً في getCustomerBalance — لا نضيفه هنا تاني!
                    // paidAmount = الكاش الجديد المدفوع وقت الأمر فقط.
                    final paidCash = parseNum(paidCtrl.text) ?? 0;
                    final discV = parseNum(discountCtrl.text) ?? 0;
                    final result = await vm.createOrder(
                      customerId: customerId,
                      lineItems: lineItems.map((i) => i.toInput()).toList(),
                      paidAmount: paidCash,
                      discountType: discountType,
                      discountValue: discV,
                    );
                    if (ctx.mounted) Navigator.pop(ctx);
                    if (context.mounted) {
                      context.showSuccess(
                        'تم تسجيل أمر البيع ✓ | الإجمالي: ${formatCurrency(result.totalAmount)}',
                      );
                    }
                    // ignore: unnecessary_statements
                    result.orderId; // reference orderId if needed later
                  } catch (e) {
                    if (context.mounted) context.showError('خطأ: $e');
                  }
                },
              ),
            ],
          );
        }, // end StatefulBuilder
      ),
    ).then((_) {
      newNameCtrl.dispose();
      newPhoneCtrl.dispose();
      paidCtrl.dispose();
      discountCtrl.dispose();
    });
  }

  static Widget _summaryRow(
    String label,
    String value,
    Color color,
    NeoTheme neo, {
    bool bold = false,
  }) => Row(
    children: [
      Text('$label: ', style: TextStyle(fontSize: 12, color: neo.textSub)),
      Text(
        value,
        style: TextStyle(
          fontSize: bold ? 14 : 12,
          fontWeight: bold ? FontWeight.bold : FontWeight.w500,
          color: color,
        ),
      ),
    ],
  );

  static void _showEditOrderDialog(
    BuildContext context,
    WidgetRef ref,
    ExitOrder order,
  ) async {
    final vm = ref.read(salesViewModelProvider.notifier);
    final existingItems = await vm.getItemsForOrder(order.id);
    final lineItems = <SaleLineDisplayItem>[];

    for (final item in existingItems) {
      final product = await vm.getProductById(item.productId);
      if (product == null) continue;
      final parts = <String>[product.category, product.type];
      parts.add('${item.unitPrice} كجم');
      lineItems.add(
        SaleLineDisplayItem(
          productId: item.productId,
          productType: product.type,
          blendRatio: '',
          weightPerBag: 0,
          bagsPerCarton: 1,
          displayName: '${product.category} - ${product.type}',
          quantity: item.quantity,
          unitType: item.unitType,
        ),
      );
    }

    if (!context.mounted) return;

    showDialog(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setState) => AlertDialog(
          title: Text('تعديل أمر بيع — ${formatDate(order.orderDate)}'),
          content: SizedBox(
            width: 600,
            child: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Row(
                    children: [
                      const Text(
                        'عناصر الطلب:',
                        style: TextStyle(fontWeight: FontWeight.bold),
                      ),
                      const Spacer(),
                      TextButton.icon(
                        onPressed: () =>
                            _addLineItem(context, ref, setState, lineItems),
                        icon: const Icon(Icons.add),
                        label: const Text('إضافة عنصر'),
                      ),
                    ],
                  ),
                  _buildLineItemsList(lineItems, setState, context, ref),
                ],
              ),
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx),
              child: const Text('إلغاء'),
            ),
            ElevatedButton.icon(
              icon: const Icon(Icons.save),
              label: const Text('حفظ التعديلات'),
              onPressed: () async {
                if (lineItems.isEmpty) {
                  if (context.mounted) {
                    context.showError('أضف عنصراً واحداً على الأقل');
                  }
                  return;
                }
                try {
                  final total = await vm.editOrder(
                    orderId: order.id,
                    lineItems: lineItems.map((i) => i.toInput()).toList(),
                    paidAmount: order.paidAmount,
                  );
                  if (ctx.mounted) Navigator.pop(ctx);
                  if (context.mounted) {
                    context.showSuccess(
                      'تم التحديث ✓ | الإجمالي الجديد: ${formatCurrency(total)}',
                    );
                  }
                } catch (e) {
                  if (context.mounted) context.showError('خطأ: $e');
                }
              },
            ),
          ],
        ),
      ),
    );
  }

  // ── Helpers ──────────────────────────────────────────────────────────────

  static Widget _buildLineItemsList(
    List<SaleLineDisplayItem> lineItems,
    StateSetter setState,
    BuildContext context,
    WidgetRef ref,
  ) {
    if (lineItems.isEmpty) {
      return const Padding(
        padding: EdgeInsets.all(16),
        child: Text(
          'اضغط "إضافة عنصر" لإضافة منتجات للطلب',
          textAlign: TextAlign.center,
        ),
      );
    }

    final grandTotal = lineItems.fold<double>(
      0,
      (s, i) => s + i.estimatedLineTotal,
    );

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const SizedBox(height: 8),
        // ── Items ──────────────────────────────────────────────────────────
        ...lineItems.asMap().entries.map((entry) {
          final i = entry.key;
          final item = entry.value;
          final qtyLabel = item.quantity == item.quantity.roundToDouble()
              ? item.quantity.toInt().toString()
              : item.quantity.toStringAsFixed(2);
          final isCaps = item.productType == 'كبسولات';
          final unitLabel = isCaps
              ? (item.unitType == 'carton' ? 'كرتونة كبيرة' : 'كرتونة صغيرة')
              : switch (item.unitType) {
                  'carton' => 'كرتونة',
                  'kilo' => 'كيلو',
                  _ => 'كيس',
                };
          final smallUnitLabel = isCaps ? 'كرتونة صغيرة' : 'كيس';
          final unitPrice = item.unitType == 'carton'
              ? item.estimatedCartonPrice
              : item.estimatedUnitPrice;

          return Container(
            margin: const EdgeInsets.only(bottom: 6),
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
            decoration: BoxDecoration(
              color: Colors.brown.withAlpha(12),
              borderRadius: BorderRadius.circular(10),
              border: Border.all(color: Colors.brown.withAlpha(40)),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Container(
                      width: 22,
                      height: 22,
                      decoration: const BoxDecoration(
                        color: AppColors.coffee,
                        shape: BoxShape.circle,
                      ),
                      child: Center(
                        child: Text(
                          '${i + 1}',
                          style: const TextStyle(
                            fontSize: 11,
                            color: Colors.white,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        item.displayName,
                        style: const TextStyle(
                          fontSize: 13,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                    ),
                    IconButton(
                      icon: const Icon(
                        Icons.edit,
                        size: 16,
                        color: Colors.orange,
                      ),
                      visualDensity: VisualDensity.compact,
                      padding: EdgeInsets.zero,
                      onPressed: () =>
                          _editLineItemQty(context, setState, lineItems, i),
                    ),
                    IconButton(
                      icon: const Icon(
                        Icons.delete,
                        size: 16,
                        color: Colors.red,
                      ),
                      visualDensity: VisualDensity.compact,
                      padding: EdgeInsets.zero,
                      onPressed: () => setState(() => lineItems.removeAt(i)),
                    ),
                  ],
                ),
                const SizedBox(height: 6),
                Wrap(
                  spacing: 6,
                  runSpacing: 4,
                  children: [
                    // Qty
                    _detailChip(
                      Icons.numbers,
                      '$qtyLabel $unitLabel',
                      Colors.blue,
                    ),
                    // Carton breakdown
                    if (item.unitType == 'carton') ...[
                      _detailChip(
                        Icons.close,
                        '${item.bagsPerCarton} $smallUnitLabel/${isCaps ? "كرتونة كبيرة" : "كرتونة"}',
                        Colors.indigo,
                      ),
                      _detailChip(
                        Icons.shopping_bag,
                        '${(item.quantity * item.bagsPerCarton).toInt()} $smallUnitLabel',
                        Colors.purple,
                      ),
                      if (!isCaps && item.weightPerBag > 0)
                        _detailChip(
                          Icons.scale,
                          '${(item.quantity * item.bagsPerCarton * item.weightPerBag).toStringAsFixed(0)} كجم',
                          Colors.teal,
                        ),
                    ] else if (item.unitType == 'bag' &&
                        !isCaps &&
                        item.weightPerBag > 0) ...[
                      _detailChip(
                        Icons.scale,
                        '${(item.quantity * item.weightPerBag).toStringAsFixed(0)} كجم',
                        Colors.teal,
                      ),
                    ],
                    // Unit price
                    if (unitPrice > 0)
                      _detailChip(
                        Icons.sell,
                        '${formatCurrency(unitPrice)} / $unitLabel',
                        Colors.teal,
                      ),
                    // Line total
                    if (item.estimatedLineTotal > 0)
                      _detailChip(
                        Icons.receipt,
                        formatCurrency(item.estimatedLineTotal),
                        AppColors.coffee,
                      ),
                  ],
                ),
              ],
            ),
          );
        }),

        // ── Grand total ────────────────────────────────────────────────────
        if (grandTotal > 0) ...[
          const SizedBox(height: 6),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
            decoration: BoxDecoration(
              color: AppColors.coffee.withAlpha(20),
              borderRadius: BorderRadius.circular(10),
              border: Border.all(color: AppColors.coffee.withAlpha(80)),
            ),
            child: Row(
              children: [
                const Icon(Icons.calculate, color: AppColors.coffee, size: 18),
                const SizedBox(width: 8),
                const Text(
                  'الإجمالي التقديري:',
                  style: TextStyle(fontWeight: FontWeight.bold, fontSize: 14),
                ),
                const Spacer(),
                Text(
                  formatCurrency(grandTotal),
                  style: const TextStyle(
                    fontWeight: FontWeight.bold,
                    fontSize: 15,
                    color: AppColors.coffee,
                  ),
                ),
              ],
            ),
          ),
        ],
      ],
    );
  }

  static Widget _detailChip(IconData icon, String label, Color color) =>
      Container(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
        decoration: BoxDecoration(
          color: color.withAlpha(20),
          borderRadius: BorderRadius.circular(8),
          border: Border.all(color: color.withAlpha(60)),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, size: 12, color: color),
            const SizedBox(width: 4),
            Text(
              label,
              style: TextStyle(
                fontSize: 11,
                color: color,
                fontWeight: FontWeight.bold,
              ),
            ),
          ],
        ),
      );

  static void _editLineItemQty(
    BuildContext context,
    StateSetter parentSetState,
    List<SaleLineDisplayItem> lineItems,
    int index,
  ) {
    final item = lineItems[index];
    final qtyCtrl = TextEditingController(
      text: item.quantity.toStringAsFixed(
        item.quantity == item.quantity.roundToDouble() ? 0 : 2,
      ),
    );
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(
          'تعديل: ${item.displayName}',
          style: const TextStyle(fontSize: 15),
        ),
        content: TextField(
          controller: qtyCtrl,
          keyboardType: const TextInputType.numberWithOptions(decimal: true),
          decoration: const InputDecoration(
            labelText: 'الكمية',
            prefixIcon: Icon(Icons.edit),
          ),
          autofocus: true,
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('إلغاء'),
          ),
          ElevatedButton(
            onPressed: () {
              final qty = parseNum(qtyCtrl.text) ?? 0;
              if (qty <= 0) return;
              parentSetState(() {
                lineItems[index] = item.copyWithQty(qty);
              });
              Navigator.pop(ctx);
            },
            child: const Text('حفظ'),
          ),
        ],
      ),
    ).then((_) => qtyCtrl.dispose());
  }

  static void _addLineItem(
    BuildContext context,
    WidgetRef ref,
    StateSetter parentSetState,
    List<SaleLineDisplayItem> lineItems,
  ) {
    final db = ref.read(databaseProvider);
    _SaleVariant? selectedVariant;
    final qtyCtrl = TextEditingController(text: '1');
    String unitType = 'bag';

    showDialog(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setState) => AlertDialog(
          title: const Text('إضافة عنصر'),
          content: SizedBox(
            width: 550,
            child: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  FutureBuilder<List<_SaleVariant>>(
                    future: _loadSaleVariants(db),
                    builder: (_, snap) {
                      if (!snap.hasData) return const AppLoading();
                      final variants = snap.data!;
                      if (variants.isEmpty) {
                        return const Padding(
                          padding: EdgeInsets.all(8),
                          child: Text(
                            'لا يوجد مخزون متاح',
                            style: TextStyle(color: Colors.red),
                          ),
                        );
                      }
                      return DropdownButtonFormField<int>(
                        decoration: const InputDecoration(
                          labelText: 'اختر المنتج *',
                        ),
                        isExpanded: true,
                        items: variants.asMap().entries.map((e) {
                          final v = e.value;
                          return DropdownMenuItem(
                            value: e.key,
                            child: Row(
                              children: [
                                Expanded(
                                  child: Text(
                                    v.displayName,
                                    style: const TextStyle(fontSize: 13),
                                  ),
                                ),
                                Container(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 8,
                                    vertical: 2,
                                  ),
                                  decoration: BoxDecoration(
                                    color:
                                        (v.stock > 0
                                                ? AppColors.success
                                                : AppColors.danger)
                                            .withAlpha(30),
                                    borderRadius: BorderRadius.circular(8),
                                  ),
                                  child: Text(
                                    '${fmtQty(v.stock)} ${v.unit}',
                                    style: TextStyle(
                                      fontSize: 11,
                                      fontWeight: FontWeight.bold,
                                      color: v.stock > 0
                                          ? AppColors.success
                                          : AppColors.danger,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          );
                        }).toList(),
                        onChanged: (idx) {
                          if (idx != null) {
                            setState(() {
                              selectedVariant = variants[idx];
                              unitType = 'bag';
                            });
                          }
                        },
                      );
                    },
                  ),
                  const SizedBox(height: 12),
                  if (selectedVariant != null) ...[
                    Builder(
                      builder: (bCtx) {
                        final isDarkLocal =
                            Theme.of(bCtx).brightness == Brightness.dark;
                        final neoLocal = NeoTheme(isDarkLocal);
                        final stockOk = selectedVariant!.stock > 0;
                        final stockColor = stockOk
                            ? AppColors.success
                            : AppColors.danger;
                        final isCaps =
                            selectedVariant!.productType == 'كبسولات';
                        final smallUnitLabel = isCaps ? 'كرتونة صغيرة' : 'كيس';
                        final bigUnitLabel = isCaps ? 'كرتونة كبيرة' : 'كرتونة';
                        return NeoBox(
                          neo: neoLocal,
                          inset: true,
                          padding: const EdgeInsets.all(12),
                          radius: 10,
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Row(
                                children: [
                                  Icon(
                                    stockOk
                                        ? Icons.inventory_2
                                        : Icons.warning_amber,
                                    color: stockColor,
                                    size: 15,
                                  ),
                                  const SizedBox(width: 6),
                                  Text(
                                    'المخزون: ',
                                    style: TextStyle(
                                      fontSize: 12,
                                      color: neoLocal.textSub,
                                    ),
                                  ),
                                  Text(
                                    '${fmtQty(selectedVariant!.stock)} ${selectedVariant!.unit}',
                                    style: TextStyle(
                                      fontSize: 13,
                                      fontWeight: FontWeight.bold,
                                      color: stockColor,
                                    ),
                                  ),
                                ],
                              ),
                              const SizedBox(height: 8),
                              Wrap(
                                spacing: 8,
                                runSpacing: 4,
                                children: [
                                  if (selectedVariant!.nextPrice > 0)
                                    _detailChip(
                                      Icons.sell,
                                      '$smallUnitLabel: ${formatCurrency(selectedVariant!.nextPrice)}',
                                      AppColors.info,
                                    ),
                                  if (selectedVariant!.nextCartonPrice > 0)
                                    _detailChip(
                                      Icons.inventory_2,
                                      '$bigUnitLabel: ${formatCurrency(selectedVariant!.nextCartonPrice)}',
                                      AppColors.coffee,
                                    ),
                                ],
                              ),
                            ],
                          ),
                        );
                      },
                    ),
                    const SizedBox(height: 12),
                    // Unit type selector — للكبسولات: كرتونة صغيرة / كرتونة كبيرة
                    Builder(
                      builder: (bCtx) {
                        final isCaps =
                            selectedVariant!.productType == 'كبسولات';
                        return Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            const Text(
                              'وحدة البيع:',
                              style: TextStyle(
                                fontWeight: FontWeight.bold,
                                fontSize: 13,
                              ),
                            ),
                            const SizedBox(height: 6),
                            SegmentedButton<String>(
                              segments: isCaps
                                  ? const [
                                      ButtonSegment(
                                        value: 'bag',
                                        label: Text('كرتونة صغيرة'),
                                        icon: Icon(Icons.coffee, size: 16),
                                      ),
                                      ButtonSegment(
                                        value: 'carton',
                                        label: Text('كرتونة كبيرة'),
                                        icon: Icon(Icons.inventory_2, size: 16),
                                      ),
                                    ]
                                  : const [
                                      ButtonSegment(
                                        value: 'bag',
                                        label: Text('كيس'),
                                        icon: Icon(
                                          Icons.shopping_bag,
                                          size: 16,
                                        ),
                                      ),
                                      ButtonSegment(
                                        value: 'carton',
                                        label: Text('كرتونة'),
                                        icon: Icon(Icons.inventory_2, size: 16),
                                      ),
                                    ],
                              selected: {unitType},
                              onSelectionChanged: (v) => setState(() {
                                unitType = v.first;
                                qtyCtrl.text = '';
                              }),
                            ),
                            const SizedBox(height: 12),
                          ],
                        );
                      },
                    ),
                  ],
                  TextField(
                    controller: qtyCtrl,
                    keyboardType: const TextInputType.numberWithOptions(
                      decimal: true,
                    ),
                    decoration: InputDecoration(
                      labelText: unitType == 'carton'
                          ? 'عدد الكراتين *'
                          : 'الكمية *',
                    ),
                  ),
                ],
              ),
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx),
              child: const Text('إلغاء'),
            ),
            ElevatedButton(
              onPressed: () {
                if (selectedVariant == null) return;
                final qty = parseNum(qtyCtrl.text) ?? 0;
                if (qty <= 0) return;
                final v = selectedVariant!;
                parentSetState(() {
                  // ابحث عن عنصر بنفس (منتج + نسبة + وزن + وحدة البيع) لدمج الكمية
                  final idx = lineItems.indexWhere(
                    (it) =>
                        it.productId == v.productId &&
                        it.blendRatio == v.blendRatio &&
                        it.weightPerBag == v.weightPerBag &&
                        it.unitType == unitType,
                  );
                  if (idx >= 0) {
                    lineItems[idx] = lineItems[idx].copyWithQty(
                      lineItems[idx].quantity + qty,
                    );
                  } else {
                    lineItems.add(
                      SaleLineDisplayItem(
                        productId: v.productId,
                        productType: v.productType,
                        blendRatio: v.blendRatio,
                        weightPerBag: v.weightPerBag,
                        bagsPerCarton: v.bagsPerCarton,
                        displayName: v.displayName,
                        quantity: qty,
                        unitType: unitType,
                        estimatedUnitPrice: v.nextPrice,
                        estimatedCartonPrice: v.nextCartonPrice,
                      ),
                    );
                  }
                });
                Navigator.pop(ctx);
              },
              child: const Text('إضافة'),
            ),
          ],
        ),
      ),
    ).then((_) => qtyCtrl.dispose());
  }

  static Future<List<_SaleVariant>> _loadSaleVariants(AppDatabase db) async {
    final products = await db.getAllProducts();
    final variants = <_SaleVariant>[];
    for (final p in products) {
      final batches = await db.getBatchesForProduct(p.id);
      final map = <String, List<Batche>>{};
      for (final b in batches) {
        final key = '${normalizeBlendRatio(b.blendRatio)}||${b.weightPerBag}';
        map.putIfAbsent(key, () => []).add(b);
      }
      for (final grpBatches in map.values) {
        final blendRatio = grpBatches.first.blendRatio;
        final weightPerBag = grpBatches.first.weightPerBag;
        final stock = grpBatches.fold<double>(
          0,
          (s, b) => s + b.quantityRemaining,
        );
        final unit = unitLabel(p.type);
        final active = grpBatches.where((b) => b.quantityRemaining > 0).toList()
          ..sort((a, b) => a.entryDate.compareTo(b.entryDate));
        final nextBagPrice = active.isNotEmpty
            ? active.first.bagSalePrice
            : 0.0;
        final nextCartonPrice = active.isNotEmpty
            ? active.first.cartonSalePrice
            : 0.0;
        final parts = <String>[p.category, p.type];
        if (blendRatio.isNotEmpty) parts.add('نسبة $blendRatio');
        if (p.type == 'كبسولات') {
          if (weightPerBag > 0) {
            parts.add('${fmtQty(weightPerBag)} كبسولة/صغيرة');
          }
        } else {
          parts.add('$weightPerBag كجم');
        }
        variants.add(
          _SaleVariant(
            productId: p.id,
            productType: p.type,
            blendRatio: blendRatio,
            weightPerBag: weightPerBag,
            bagsPerCarton: grpBatches.first.bagsPerCarton,
            displayName: parts.join(' - '),
            stock: stock,
            totalKg: stock * weightPerBag,
            unit: unit,
            nextPrice: nextBagPrice,
            nextCartonPrice: nextCartonPrice,
          ),
        );
      }
    }
    return variants;
  }
}

// ─── Order Card ───────────────────────────────────────────────────────────────

class _OrderCard extends ConsumerWidget {
  final ExitOrder order;
  const _OrderCard({required this.order});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final neo = NeoTheme(isDark);
    final remaining = order.totalAmount - order.paidAmount;

    final statusColor = switch (order.status) {
      'paid' => Colors.green,
      'partial' => Colors.orange,
      _ => Colors.red,
    };
    final statusIcon = switch (order.status) {
      'paid' => Icons.check_circle,
      'partial' => Icons.timelapse,
      _ => Icons.cancel,
    };
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: NeoBox(
        neo: neo,
        padding: EdgeInsets.zero,
        radius: 14,
        child: Theme(
          data: Theme.of(context).copyWith(dividerColor: neo.divider),
          child: ExpansionTile(
            backgroundColor: Colors.transparent,
            collapsedBackgroundColor: Colors.transparent,
            shape: const Border(),
            collapsedShape: const Border(),
            tilePadding: const EdgeInsets.symmetric(
              horizontal: 16,
              vertical: 8,
            ),
            leading: Container(
              width: 40,
              height: 40,
              decoration: BoxDecoration(
                color: statusColor.withAlpha(isDark ? 40 : 30),
                shape: BoxShape.circle,
              ),
              child: Icon(
                statusIcon,
                color: isDark ? statusColor.withAlpha(220) : statusColor,
                size: 22,
              ),
            ),
            trailing: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                IconButton(
                  icon: const Icon(Icons.edit, size: 18, color: Colors.orange),
                  tooltip: 'تعديل',
                  onPressed: () =>
                      SalesScreen._showEditOrderDialog(context, ref, order),
                ),
                IconButton(
                  icon: const Icon(Icons.delete, size: 18, color: Colors.red),
                  tooltip: 'حذف',
                  onPressed: () => _confirmDelete(context, ref),
                ),
                const Icon(Icons.expand_more),
              ],
            ),
            title: FutureBuilder<List<Customer>>(
              future: ref
                  .read(salesViewModelProvider.notifier)
                  .getAllCustomers(),
              builder: (_, snap) {
                final name =
                    snap.data
                        ?.firstWhere(
                          (c) => c.id == order.customerId,
                          orElse: () => const Customer(
                            id: '',
                            name: 'غير معروف',
                            phone: '',
                            address: '',
                            notes: '',
                            createdAt: 0,
                          ),
                        )
                        .name ??
                    '...';
                return Text(
                  name,
                  style: TextStyle(
                    fontWeight: FontWeight.bold,
                    fontSize: 15,
                    color: neo.text,
                  ),
                );
              },
            ),
            subtitle: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const SizedBox(height: 2),
                Text(
                  formatDate(order.orderDate),
                  style: TextStyle(fontSize: 12, color: neo.textSub),
                ),
                const SizedBox(height: 2),
                Row(
                  children: [
                    Text(
                      'الإجمالي: ',
                      style: TextStyle(fontSize: 12, color: neo.textSub),
                    ),
                    Text(
                      formatCurrency(order.totalAmount),
                      style: TextStyle(
                        fontSize: 12,
                        color: neo.text,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    const SizedBox(width: 12),
                    Text(
                      'المدفوع: ',
                      style: TextStyle(fontSize: 12, color: neo.textSub),
                    ),
                    Text(
                      formatCurrency(order.paidAmount),
                      style: const TextStyle(
                        fontSize: 12,
                        color: AppColors.success,
                      ),
                    ),
                    if (remaining > 0) ...[
                      const SizedBox(width: 12),
                      Text(
                        'المتبقي: ',
                        style: TextStyle(fontSize: 12, color: neo.textSub),
                      ),
                      Text(
                        formatCurrency(remaining),
                        style: const TextStyle(
                          fontSize: 12,
                          color: AppColors.danger,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                    ],
                  ],
                ),
                if (order.discountAmount > 0) ...[
                  const SizedBox(height: 2),
                  Row(
                    children: [
                      Text(
                        'خصم: ',
                        style: TextStyle(fontSize: 12, color: neo.textSub),
                      ),
                      Text(
                        formatCurrency(order.discountAmount),
                        style: const TextStyle(
                          fontSize: 12,
                          color: Colors.orange,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                      if (order.discountType == 'percent')
                        Text(
                          ' (نسبة)',
                          style: TextStyle(fontSize: 11, color: neo.textSub),
                        ),
                    ],
                  ),
                ],
              ],
            ),
            children: [
              Container(height: 1, color: neo.divider),
              FutureBuilder<List<ExitOrderItem>>(
                future: ref
                    .read(salesViewModelProvider.notifier)
                    .getItemsForOrder(order.id),
                builder: (_, snap) {
                  final items = snap.data ?? [];
                  if (items.isEmpty) {
                    return Padding(
                      padding: const EdgeInsets.all(16),
                      child: Text(
                        'لا توجد عناصر',
                        style: TextStyle(color: neo.textSub),
                      ),
                    );
                  }
                  return Padding(
                    padding: const EdgeInsets.all(12),
                    child: Table(
                      border: TableBorder.all(color: neo.divider, width: 0.5),
                      columnWidths: const {
                        0: FlexColumnWidth(2.5),
                        1: FlexColumnWidth(1),
                        2: FlexColumnWidth(1),
                        3: FlexColumnWidth(1.5),
                        4: FlexColumnWidth(1.5),
                      },
                      children: [
                        _tableHeader(neo, isDark),
                        ...items.map((item) => _tableRow(ref, neo, item)),
                      ],
                    ),
                  );
                },
              ),
              const SizedBox(height: 8),
            ],
          ),
        ),
      ),
    );
  }

  TableRow _tableHeader(NeoTheme neo, bool isDark) => TableRow(
    decoration: BoxDecoration(
      color: isDark ? AppColors.tableHeaderDark : Colors.brown.shade50,
    ),
    children: ['المنتج', 'الكمية', 'الوحدة', 'سعر الوحدة', 'الإجمالي']
        .map(
          (t) => Padding(
            padding: const EdgeInsets.all(8),
            child: Text(
              t,
              style: TextStyle(
                fontWeight: FontWeight.bold,
                color: neo.text,
                fontSize: 12,
              ),
            ),
          ),
        )
        .toList(),
  );

  TableRow _tableRow(WidgetRef ref, NeoTheme neo, ExitOrderItem item) =>
      TableRow(
        decoration: BoxDecoration(color: neo.bg),
        children: [
          Padding(
            padding: const EdgeInsets.all(8),
            child: FutureBuilder<Product?>(
              future: ref
                  .read(salesViewModelProvider.notifier)
                  .getProductById(item.productId),
              builder: (_, s) => Text(
                s.data != null
                    ? '${s.data!.category} - ${s.data!.type}'
                    : '...',
                style: TextStyle(
                  color: neo.text,
                  fontSize: 12,
                  fontWeight: FontWeight.w500,
                ),
              ),
            ),
          ),
          Padding(
            padding: const EdgeInsets.all(8),
            child: Text(
              item.quantity == item.quantity.roundToDouble()
                  ? item.quantity.toInt().toString()
                  : item.quantity.toStringAsFixed(2),
              style: TextStyle(color: neo.text, fontSize: 12),
            ),
          ),
          Padding(
            padding: const EdgeInsets.all(8),
            child: Text(
              item.unitType == 'bag' ? 'وحدة' : 'كرتونة',
              style: TextStyle(color: neo.text, fontSize: 12),
            ),
          ),
          Padding(
            padding: const EdgeInsets.all(8),
            child: Text(
              formatCurrency(item.unitPrice),
              style: TextStyle(color: neo.text, fontSize: 12),
            ),
          ),
          Padding(
            padding: const EdgeInsets.all(8),
            child: Text(
              formatCurrency(item.lineTotal),
              style: TextStyle(
                color: neo.text,
                fontSize: 12,
                fontWeight: FontWeight.bold,
              ),
            ),
          ),
        ],
      );

  void _confirmDelete(BuildContext context, WidgetRef ref) async {
    final confirmed = await showConfirmDialog(
      context,
      title: 'حذف أمر البيع',
      content:
          'سيتم إرجاع الكميات للمخزون وحذف الأمر نهائياً.\nالإجمالي: ${formatCurrency(order.totalAmount)}',
      confirmLabel: 'حذف',
    );
    if (confirmed && context.mounted) {
      await ref.read(salesViewModelProvider.notifier).deleteOrder(order.id);
      if (context.mounted) {
        context.showSuccess('تم حذف أمر البيع وإرجاع المخزون ✓');
      }
    }
  }
}

// ─── Value Objects ────────────────────────────────────────────────────────────

/// Display model for a line item in the sale dialog.
class SaleLineDisplayItem {
  final String productId;
  final String productType;
  final String blendRatio;
  final double weightPerBag;
  final int bagsPerCarton;
  final String displayName;
  final double quantity;
  final String unitType;

  /// Estimated unit price (bag sale price from FIFO batch, or carton = bag × bagsPerCarton)
  final double estimatedUnitPrice;

  /// Estimated carton sale price
  final double estimatedCartonPrice;

  const SaleLineDisplayItem({
    required this.productId,
    required this.productType,
    required this.blendRatio,
    required this.weightPerBag,
    required this.bagsPerCarton,
    required this.displayName,
    required this.quantity,
    required this.unitType,
    this.estimatedUnitPrice = 0,
    this.estimatedCartonPrice = 0,
  });

  double get estimatedLineTotal {
    if (unitType == 'carton') return quantity * estimatedCartonPrice;
    return quantity * estimatedUnitPrice;
  }

  SaleLineDisplayItem copyWithQty(double newQty) => SaleLineDisplayItem(
    productId: productId,
    productType: productType,
    blendRatio: blendRatio,
    weightPerBag: weightPerBag,
    bagsPerCarton: bagsPerCarton,
    displayName: displayName,
    quantity: newQty,
    unitType: unitType,
    estimatedUnitPrice: estimatedUnitPrice,
    estimatedCartonPrice: estimatedCartonPrice,
  );

  SaleLineInput toInput() => (
    productId: productId,
    blendRatio: blendRatio,
    weightPerBag: weightPerBag,
    bagsPerCarton: bagsPerCarton,
    quantity: quantity,
    unitType: unitType,
  );
}

// ─── Floating Action Button ───────────────────────────────────────────────────

class _SaleFab extends StatelessWidget {
  final NeoTheme neo;
  final VoidCallback onTap;
  const _SaleFab({required this.neo, required this.onTap});

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 14),
        decoration: BoxDecoration(
          color: AppColors.coffee,
          borderRadius: BorderRadius.circular(18),
          boxShadow: [
            BoxShadow(
              color: AppColors.coffee.withAlpha(100),
              blurRadius: 16,
              offset: const Offset(0, 6),
            ),
            BoxShadow(
              color: Colors.black.withAlpha(40),
              blurRadius: 8,
              offset: const Offset(0, 3),
            ),
          ],
        ),
        child: const Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(Icons.add_shopping_cart, color: Colors.white, size: 22),
            SizedBox(width: 8),
            Text(
              'أمر بيع جديد',
              style: TextStyle(
                color: Colors.white,
                fontWeight: FontWeight.bold,
                fontSize: 14,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _SaleVariant {
  final String productId;
  final String productType;
  final String blendRatio;
  final double weightPerBag;
  final int bagsPerCarton;
  final String displayName;
  final double stock;
  final double totalKg;
  final String unit;
  final double nextPrice;
  final double nextCartonPrice;

  const _SaleVariant({
    required this.productId,
    required this.productType,
    required this.blendRatio,
    required this.weightPerBag,
    required this.bagsPerCarton,
    required this.displayName,
    required this.stock,
    required this.totalKg,
    required this.unit,
    required this.nextPrice,
    required this.nextCartonPrice,
  });
}
