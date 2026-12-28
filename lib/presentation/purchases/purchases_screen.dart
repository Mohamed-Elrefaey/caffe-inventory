import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:drift/drift.dart' show Value;
import 'package:uuid/uuid.dart';

import '../../core/app_colors.dart';
import '../../core/neo_theme.dart';
import '../../core/providers.dart';
import '../../core/utils.dart';
import '../../data/database/app_database.dart';
import '../shared/widgets.dart';
import '../products/products_provider.dart';
import 'batches_provider.dart';

// ─── Screen ──────────────────────────────────────────────────────────────────

class PurchasesScreen extends ConsumerWidget {
  const PurchasesScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final productsAsync = ref.watch(productsProvider);
    final batchesAsync = ref.watch(batchesProvider);
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final neo = NeoTheme(isDark);

    return AppScreenLayout(
      title: 'المخزن',
      neo: neo,
      countLabel: productsAsync.maybeWhen(
        data: (p) => '${p.length} منتج',
        orElse: () => null,
      ),
      floatingActionButton: _PurchaseFab(
        neo: neo,
        onTap: () => showEntryOrderDialog(context, ref),
      ),
      body: productsAsync.when(
        loading: () => const AppLoading(),
        error: (e, _) => Center(child: Text('خطأ: $e')),
        data: (products) {
          if (products.isEmpty) {
            return AppEmptyState(
              icon: Icons.inventory_2_outlined,
              title: 'لا توجد منتجات بعد',
              subtitle: 'أضف منتجات من شاشة المنتجات أولاً',
              neo: neo,
            );
          }
          return batchesAsync.when(
            loading: () => const AppLoading(),
            error: (e, _) => Center(child: Text('خطأ: $e')),
            data: (allBatches) {
              // بطاقة مستقلة لكل (منتج + نسبة + وزن الكيس) — لا دمج بين المختلفين
              final cards = <_StockCard>[];
              for (final p in products) {
                final pBatches = allBatches
                    .where((b) => b.productId == p.id)
                    .toList();
                // جمّع الدفعات حسب (نسبة + وزن الكيس)
                final keyMap = <String, List<Batche>>{};
                for (final b in pBatches) {
                  final k = '${b.blendRatio}||${b.weightPerBag}';
                  keyMap.putIfAbsent(k, () => []).add(b);
                }
                if (keyMap.isEmpty) keyMap[''] = [];
                final sortedKeys = keyMap.keys.toList()..sort();
                for (final k in sortedKeys) {
                  final rBatches = keyMap[k]!;
                  final remaining = rBatches.fold<double>(
                    0,
                    (s, b) => s + b.quantityRemaining,
                  );
                  final received = rBatches.fold<double>(
                    0,
                    (s, b) => s + b.quantityReceived,
                  );
                  final active =
                      rBatches.where((b) => b.quantityRemaining > 0).toList()
                        ..sort((a, b) => a.entryDate.compareTo(b.entryDate));
                  final fifo = active.isNotEmpty ? active.first : null;
                  // آخر دفعة لإظهار أحدث سعر + هامش ربح
                  final sorted = [...rBatches]
                    ..sort((a, b) => b.entryDate.compareTo(a.entryDate));
                  final last = sorted.isNotEmpty ? sorted.first : null;
                  final ratio = last?.blendRatio ?? '';
                  double? profitPct;
                  if (last != null &&
                      last.bagsPerCarton > 0 &&
                      last.bagSalePrice > 0) {
                    final bagCost =
                        last.cartonPurchasePrice / last.bagsPerCarton;
                    profitPct =
                        (last.bagSalePrice - bagCost) / last.bagSalePrice * 100;
                  }
                  cards.add(
                    _StockCard(
                      product: p,
                      blendRatio: ratio,
                      remaining: remaining,
                      received: received,
                      batchCount: rBatches.length,
                      nextPrice: last?.bagSalePrice,
                      nextCartonPrice: last?.cartonSalePrice,
                      profitPct: profitPct,
                      weightPerBag:
                          fifo?.weightPerBag ?? last?.weightPerBag ?? 0,
                      bagsPerCarton:
                          fifo?.bagsPerCarton ?? last?.bagsPerCarton ?? 0,
                      neo: neo,
                      isDark: isDark,
                      onAddBatch: () => showEntryOrderDialog(
                        context,
                        ref,
                        preselectedProductId: p.id,
                      ),
                      onShowBatches: () =>
                          _showBatchesSheet(context, ref, p, rBatches, neo),
                    ),
                  );
                }
              }

              return ListView(
                padding: const EdgeInsets.fromLTRB(16, 16, 16, 100),
                children: [
                  // ── ملخص سريع ──────────────────────────────────────────
                  _SummaryBar(
                    neo: neo,
                    totalProducts: products.length,
                    totalBags: allBatches
                        .fold<double>(0, (s, b) => s + b.quantityRemaining)
                        .toInt(),
                    outOfStock: cards.where((c) => c.remaining <= 0).length,
                  ),
                  const SizedBox(height: 16),
                  // ── بطاقات المنتجات ────────────────────────────────────
                  ...cards,
                ],
              );
            },
          );
        },
      ),
    );
  }

  // ── Batch sheet ───────────────────────────────────────────────────────────

  void _showBatchesSheet(
    BuildContext context,
    WidgetRef ref,
    Product product,
    List<Batche> batches,
    NeoTheme neo,
  ) {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: neo.bg,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (_) => DraggableScrollableSheet(
        expand: false,
        initialChildSize: 0.6,
        maxChildSize: 0.92,
        builder: (_, ctrl) => Column(
          children: [
            const SizedBox(height: 8),
            Container(
              width: 40,
              height: 4,
              decoration: BoxDecoration(
                color: neo.divider,
                borderRadius: BorderRadius.circular(4),
              ),
            ),
            const SizedBox(height: 12),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 20),
              child: Row(
                children: [
                  const Icon(
                    Icons.local_shipping,
                    color: AppColors.coffee,
                    size: 22,
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      'دفعات: ${product.category}${product.type.isNotEmpty ? ' — ${product.type}' : ''}',
                      style: TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.bold,
                        color: neo.text,
                      ),
                    ),
                  ),
                  TextButton.icon(
                    icon: const Icon(Icons.add, size: 16),
                    label: const Text('دفعة جديدة'),
                    onPressed: () {
                      Navigator.pop(context);
                      showEntryOrderDialog(
                        context,
                        ref,
                        preselectedProductId: product.id,
                      );
                    },
                  ),
                ],
              ),
            ),
            Divider(color: neo.divider),
            Expanded(
              child: batches.isEmpty
                  ? Center(
                      child: Text(
                        'لا توجد دفعات بعد',
                        style: TextStyle(color: neo.textSub),
                      ),
                    )
                  : ListView.separated(
                      controller: ctrl,
                      padding: const EdgeInsets.symmetric(
                        horizontal: 16,
                        vertical: 8,
                      ),
                      separatorBuilder: (_, _) =>
                          Divider(color: neo.divider, height: 1),
                      itemCount: batches.length,
                      itemBuilder: (_, i) {
                        final b = batches[i];
                        final sold = b.quantityReceived - b.quantityRemaining;
                        final canDelete = sold < 0.01;
                        return ListTile(
                          contentPadding: EdgeInsets.zero,
                          leading: CircleAvatar(
                            radius: 18,
                            backgroundColor: b.quantityRemaining > 0
                                ? Colors.green.withAlpha(30)
                                : Colors.grey.withAlpha(30),
                            child: Icon(
                              b.quantityRemaining > 0
                                  ? Icons.check
                                  : Icons.remove,
                              size: 16,
                              color: b.quantityRemaining > 0
                                  ? Colors.green
                                  : Colors.grey,
                            ),
                          ),
                          title: Text(
                            '${formatDateShort(b.entryDate)}  •  '
                            '${fmtQty(b.quantityRemaining)} / ${fmtQty(b.quantityReceived)} متبقي',
                            style: TextStyle(
                              fontSize: 13,
                              color: neo.text,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                          subtitle: Text(
                            'شراء/كرتونة: ${formatCurrency(b.cartonPurchasePrice)}  |  '
                            'بيع/كيس: ${formatCurrency(b.bagSalePrice)}'
                            '${b.blendRatio.isNotEmpty ? "  |  نسبة: ${b.blendRatio}" : ""}',
                            style: TextStyle(fontSize: 11, color: neo.textSub),
                          ),
                          trailing: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              IconButton(
                                icon: const Icon(
                                  Icons.edit,
                                  size: 18,
                                  color: Colors.orange,
                                ),
                                tooltip: 'تعديل الأسعار',
                                onPressed: () {
                                  Navigator.pop(context);
                                  _showEditBatchDialog(context, ref, b, neo);
                                },
                              ),
                              IconButton(
                                icon: Icon(
                                  Icons.delete,
                                  size: 18,
                                  color: canDelete
                                      ? Colors.red
                                      : Colors.grey.shade400,
                                ),
                                tooltip: canDelete
                                    ? 'حذف الدفعة'
                                    : 'لا يمكن الحذف (تم البيع منها)',
                                onPressed: canDelete
                                    ? () async {
                                        Navigator.pop(context);
                                        final ok = await showConfirmDialog(
                                          context,
                                          title: 'حذف دفعة الشراء',
                                          content:
                                              'هذه الدفعة لم يُبَع منها شيء. هل تريد حذفها نهائياً؟',
                                        );
                                        if (ok) {
                                          await ref
                                              .read(databaseProvider)
                                              .deleteBatch(b.id);
                                          if (context.mounted) {
                                            context.showSuccess(
                                              'تم حذف الدفعة ✓',
                                            );
                                          }
                                        }
                                      }
                                    : null,
                              ),
                            ],
                          ),
                        );
                      },
                    ),
            ),
          ],
        ),
      ),
    );
  }

  // ── Edit batch dialog ─────────────────────────────────────────────────────

  void _showEditBatchDialog(
    BuildContext context,
    WidgetRef ref,
    Batche batch,
    NeoTheme neo,
  ) => showEditBatchDialog(context, ref, batch, neo);

  static void showEditBatchDialog(
    BuildContext context,
    WidgetRef ref,
    Batche batch,
    NeoTheme neo,
  ) {
    final blendRatioCtrl = TextEditingController(text: batch.blendRatio);
    final weightCtrl = TextEditingController(
      text: batch.weightPerBag.toString(),
    );
    final bagsPerCartonCtrl = TextEditingController(
      text: batch.bagsPerCarton.toString(),
    );
    final cartonsCtrl = TextEditingController(
      text: batch.cartonsReceived.toString(),
    );
    final remainingCtrl = TextEditingController(
      text: batch.quantityRemaining.toStringAsFixed(
        batch.quantityRemaining == batch.quantityRemaining.roundToDouble()
            ? 0
            : 2,
      ),
    );
    final cartonPurchaseCtrl = TextEditingController(
      text: batch.cartonPurchasePrice.toStringAsFixed(2),
    );
    final cartonSaleCtrl = TextEditingController(
      text: batch.cartonSalePrice.toStringAsFixed(2),
    );
    final bagSaleCtrl = TextEditingController(
      text: batch.bagSalePrice.toStringAsFixed(2),
    );
    final notesCtrl = TextEditingController(text: batch.notes);

    showDialog(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setState) {
          final cp = parseNum(cartonPurchaseCtrl.text) ?? 0;
          final bpc = parseInt(bagsPerCartonCtrl.text) ?? batch.bagsPerCarton;
          final autoPrice = bpc > 0 ? cp / bpc : 0.0;
          final cartons = parseInt(cartonsCtrl.text) ?? batch.cartonsReceived;
          final newTotal = cartons * bpc;
          return AlertDialog(
            title: const Text('تعديل شامل للدفعة'),
            content: SizedBox(
              width: 500,
              child: SingleChildScrollView(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    const Text(
                      'المواصفات:',
                      style: TextStyle(
                        fontWeight: FontWeight.bold,
                        fontSize: 14,
                      ),
                    ),
                    const SizedBox(height: 8),
                    TextField(
                      controller: blendRatioCtrl,
                      decoration: const InputDecoration(
                        labelText: 'نسبة الخلط',
                        prefixIcon: Icon(Icons.blender),
                      ),
                    ),
                    const SizedBox(height: 12),
                    Row(
                      children: [
                        Expanded(
                          child: TextField(
                            controller: weightCtrl,
                            keyboardType: TextInputType.number,
                            decoration: const InputDecoration(
                              labelText: 'وزن/عدد الكيس',
                            ),
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: TextField(
                            controller: bagsPerCartonCtrl,
                            keyboardType: TextInputType.number,
                            decoration: const InputDecoration(
                              labelText: 'أكياس/كرتونة',
                            ),
                            onChanged: (_) => setState(() {}),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 12),
                    Row(
                      children: [
                        Expanded(
                          child: TextField(
                            controller: cartonsCtrl,
                            keyboardType: TextInputType.number,
                            decoration: const InputDecoration(
                              labelText: 'كراتين مستلمة',
                            ),
                            onChanged: (_) => setState(() {}),
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: TextField(
                            controller: remainingCtrl,
                            keyboardType: TextInputType.number,
                            decoration: InputDecoration(
                              labelText: 'المتبقي (وحدة)',
                              helperText: 'إجمالي: $newTotal',
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 16),
                    const Divider(),
                    const Text(
                      'الأسعار:',
                      style: TextStyle(
                        fontWeight: FontWeight.bold,
                        fontSize: 14,
                      ),
                    ),
                    const SizedBox(height: 8),
                    TextField(
                      controller: cartonPurchaseCtrl,
                      keyboardType: TextInputType.number,
                      decoration: const InputDecoration(
                        labelText: 'سعر شراء الكرتونة الكبيرة',
                      ),
                      onChanged: (_) => setState(() {}),
                    ),
                    const SizedBox(height: 6),
                    Text(
                      'سعر الكيس التلقائي: ${formatCurrency(autoPrice)}',
                      style: const TextStyle(fontSize: 12, color: Colors.grey),
                    ),
                    const SizedBox(height: 12),
                    Row(
                      children: [
                        Expanded(
                          child: TextField(
                            controller: cartonSaleCtrl,
                            keyboardType: TextInputType.number,
                            decoration: const InputDecoration(
                              labelText: 'بيع الكرتونة الكبيرة',
                            ),
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: TextField(
                            controller: bagSaleCtrl,
                            keyboardType: TextInputType.number,
                            decoration: const InputDecoration(
                              labelText: 'بيع الكيس/الصغيرة',
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 12),
                    TextField(
                      controller: notesCtrl,
                      decoration: const InputDecoration(labelText: 'ملاحظات'),
                    ),
                  ],
                ),
              ),
            ),
            actions: [
              TextButton(
                onPressed: () async {
                  final ok = await showConfirmDialog(
                    context,
                    title: 'حذف نهائي للدفعة',
                    content:
                        'سيتم حذف الدفعة وأي عناصر بيع مرتبطة بها. لا يمكن التراجع!',
                    confirmLabel: 'حذف',
                  );
                  if (ok && ctx.mounted) {
                    await ref.read(databaseProvider).forceDeleteBatch(batch.id);
                    if (ctx.mounted) Navigator.pop(ctx);
                    if (context.mounted) context.showSuccess('تم حذف الدفعة ✓');
                  }
                },
                child: const Text(
                  'حذف نهائي',
                  style: TextStyle(color: Colors.red),
                ),
              ),
              TextButton(
                onPressed: () => Navigator.pop(ctx),
                child: const Text('إلغاء'),
              ),
              ElevatedButton(
                onPressed: () async {
                  final newBagSalePrice =
                      parseNum(bagSaleCtrl.text) ?? batch.bagSalePrice;
                  final newCartonSalePrice =
                      parseNum(cartonSaleCtrl.text) ?? batch.cartonSalePrice;
                  final dbLocal = ref.read(databaseProvider);
                  await dbLocal.updateBatchFull(
                    batchId: batch.id,
                    blendRatio: normalizeBlendRatio(blendRatioCtrl.text),
                    weightPerBag:
                        parseNum(weightCtrl.text) ?? batch.weightPerBag,
                    bagsPerCarton:
                        parseInt(bagsPerCartonCtrl.text) ?? batch.bagsPerCarton,
                    cartonsReceived:
                        parseInt(cartonsCtrl.text) ?? batch.cartonsReceived,
                    quantityRemaining:
                        parseNum(remainingCtrl.text) ?? batch.quantityRemaining,
                    cartonPurchasePrice:
                        parseNum(cartonPurchaseCtrl.text) ??
                        batch.cartonPurchasePrice,
                    cartonSalePrice: newCartonSalePrice,
                    bagSalePrice: newBagSalePrice,
                    notes: notesCtrl.text,
                  );
                  // نشر السعر الجديد على الدفعات النشطة بنفس (منتج + نسبة + وزن الكيس)
                  await dbLocal.propagateSalePricesToActiveBatches(
                    productId: batch.productId,
                    blendRatio: normalizeBlendRatio(blendRatioCtrl.text),
                    weightPerBag:
                        parseNum(weightCtrl.text) ?? batch.weightPerBag,
                    newBagSalePrice: newBagSalePrice,
                    newCartonSalePrice: newCartonSalePrice,
                    exceptBatchId: batch.id,
                  );
                  if (ctx.mounted) Navigator.pop(ctx);
                  if (context.mounted) context.showSuccess('تم تحديث الدفعة ✓');
                },
                child: const Text('حفظ'),
              ),
            ],
          );
        },
      ),
    ).then((_) {
      blendRatioCtrl.dispose();
      weightCtrl.dispose();
      bagsPerCartonCtrl.dispose();
      cartonsCtrl.dispose();
      remainingCtrl.dispose();
      cartonPurchaseCtrl.dispose();
      cartonSaleCtrl.dispose();
      bagSaleCtrl.dispose();
      notesCtrl.dispose();
    });
  }

  // ── Entry order dialog ────────────────────────────────────────────────────

  static Future<void> showEntryOrderDialog(
    BuildContext context,
    WidgetRef ref, {
    String? preselectedProductId,
  }) async {
    final db = ref.read(databaseProvider);
    String? selectedCategory;
    String? selectedProductId;
    String selectedProductType = 'حب';
    List<String> existingRatios = [];
    List<Batche> existingBatches = [];
    bool pricesSuggested = false;

    // إذا تم تمرير منتج مسبق — حمّله مباشرة
    if (preselectedProductId != null) {
      final p = await db.getProductById(preselectedProductId);
      if (p != null) {
        selectedCategory = p.category;
        selectedProductId = p.id;
        selectedProductType = p.type;
        final batches = await db.getBatchesForProduct(p.id);
        existingRatios = batches
            .map((b) => b.blendRatio)
            .where((r) => r.isNotEmpty)
            .toSet()
            .toList();
        existingBatches = batches;
      }
    }

    final blendRatioCtrl = TextEditingController();
    final weightPerBagCtrl = TextEditingController();
    final bagsPerCartonCtrl = TextEditingController();
    final cartonsCtrl = TextEditingController();
    final cartonPurchasePriceCtrl = TextEditingController();
    final cartonSalePriceCtrl = TextEditingController();
    final bagSalePriceCtrl = TextEditingController();
    final notesCtrl = TextEditingController();

    // ← نحفظ الـ future مرة واحدة فقط عشان setState ما يعيدش استدعاء DB
    final productsFuture = db.getAllProducts();

    await showDialog(
      // ignore: use_build_context_synchronously
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setState) {
          final cartons = parseInt(cartonsCtrl.text) ?? 0;
          final bagsPerCarton = parseInt(bagsPerCartonCtrl.text) ?? 0;
          final totalBags = cartons * bagsPerCarton;

          return AlertDialog(
            title: const Text('تسجيل دفعة شراء جديدة'),
            content: SizedBox(
              width: 500,
              child: SingleChildScrollView(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    // ── Product selection ──────────────────────────────────
                    FutureBuilder<List<Product>>(
                      future: productsFuture,
                      builder: (ctx, snap) {
                        final products = snap.data ?? [];
                        if (products.isEmpty) {
                          return const Padding(
                            padding: EdgeInsets.all(8),
                            child: Text(
                              'لا توجد منتجات. أضف منتج أولاً.',
                              style: TextStyle(color: Colors.red),
                            ),
                          );
                        }
                        final categories = products
                            .map((p) => p.category)
                            .toSet()
                            .toList();
                        final typesForCategory = selectedCategory != null
                            ? products
                                  .where((p) => p.category == selectedCategory)
                                  .toList()
                            : <Product>[];
                        return Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            DropdownButtonFormField<String>(
                              decoration: const InputDecoration(
                                labelText: 'الصنف *',
                                prefixIcon: Icon(Icons.category),
                              ),
                              // ignore: deprecated_member_use
                              value: selectedCategory,
                              items: categories
                                  .map(
                                    (c) => DropdownMenuItem(
                                      value: c,
                                      child: Text(c),
                                    ),
                                  )
                                  .toList(),
                              onChanged: (v) => setState(() {
                                selectedCategory = v;
                                selectedProductId = null;
                                existingRatios = [];
                              }),
                            ),
                            if (selectedCategory != null) ...[
                              const SizedBox(height: 12),
                              DropdownButtonFormField<String>(
                                decoration: const InputDecoration(
                                  labelText: 'النوع *',
                                  prefixIcon: Icon(Icons.coffee),
                                ),
                                // ignore: deprecated_member_use
                                value: selectedProductId,
                                items: typesForCategory
                                    .map(
                                      (p) => DropdownMenuItem(
                                        value: p.id,
                                        child: Text(p.type),
                                      ),
                                    )
                                    .toList(),
                                onChanged: (v) async {
                                  final p = products.firstWhere(
                                    (p) => p.id == v,
                                  );
                                  setState(() {
                                    selectedProductId = v;
                                    selectedProductType = p.type;
                                    existingRatios = [];
                                    existingBatches = [];
                                    pricesSuggested = false;
                                    blendRatioCtrl.clear();
                                  });
                                  if (v != null) {
                                    final batches = await db
                                        .getBatchesForProduct(v);
                                    final ratios = batches
                                        .map((b) => b.blendRatio)
                                        .where((r) => r.isNotEmpty)
                                        .toSet()
                                        .toList();
                                    setState(() {
                                      existingBatches = batches;
                                      existingRatios = ratios;
                                    });
                                  }
                                },
                              ),
                            ],
                          ],
                        );
                      },
                    ),
                    const SizedBox(height: 16),
                    const Divider(),
                    const Text(
                      'مواصفات الدفعة:',
                      style: TextStyle(
                        fontWeight: FontWeight.bold,
                        fontSize: 15,
                      ),
                    ),
                    const SizedBox(height: 8),

                    // Blend ratio chips
                    if (existingRatios.isNotEmpty) ...[
                      Wrap(
                        spacing: 6,
                        runSpacing: 4,
                        children: [
                          Text(
                            'النسب الموجودة: ',
                            style: TextStyle(
                              fontSize: 12,
                              color: Colors.grey.shade600,
                            ),
                          ),
                          ...existingRatios.map(
                            (r) => ActionChip(
                              label: Text(
                                r,
                                style: const TextStyle(fontSize: 12),
                              ),
                              avatar: const Icon(Icons.auto_fix_high, size: 16),
                              backgroundColor: Colors.amber.shade50,
                              visualDensity: VisualDensity.compact,
                              onPressed: () {
                                final matching =
                                    existingBatches
                                        .where((b) => b.blendRatio == r)
                                        .toList()
                                      ..sort(
                                        (a, b) =>
                                            b.entryDate.compareTo(a.entryDate),
                                      );
                                setState(() {
                                  blendRatioCtrl.text = r;
                                  if (matching.isNotEmpty) {
                                    final last = matching.first;
                                    weightPerBagCtrl.text = last.weightPerBag
                                        .toStringAsFixed(
                                          last.weightPerBag % 1 == 0 ? 0 : 1,
                                        );
                                    bagsPerCartonCtrl.text = last.bagsPerCarton
                                        .toString();
                                    cartonPurchasePriceCtrl.text = last
                                        .cartonPurchasePrice
                                        .toStringAsFixed(
                                          last.cartonPurchasePrice % 1 == 0
                                              ? 0
                                              : 2,
                                        );
                                    cartonSalePriceCtrl.text = last
                                        .cartonSalePrice
                                        .toStringAsFixed(
                                          last.cartonSalePrice % 1 == 0 ? 0 : 2,
                                        );
                                    bagSalePriceCtrl.text = last.bagSalePrice
                                        .toStringAsFixed(
                                          last.bagSalePrice % 1 == 0 ? 0 : 2,
                                        );
                                    pricesSuggested = true;
                                  }
                                });
                              },
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 6),
                    ],

                    // Banner: أسعار مقترحة
                    if (pricesSuggested)
                      Container(
                        margin: const EdgeInsets.only(bottom: 10),
                        padding: const EdgeInsets.symmetric(
                          horizontal: 12,
                          vertical: 8,
                        ),
                        decoration: BoxDecoration(
                          color: Colors.green.shade50,
                          borderRadius: BorderRadius.circular(8),
                          border: Border.all(color: Colors.green.shade200),
                        ),
                        child: Row(
                          children: [
                            Icon(
                              Icons.auto_fix_high,
                              size: 16,
                              color: Colors.green.shade700,
                            ),
                            const SizedBox(width: 8),
                            Expanded(
                              child: Text(
                                'تم اقتراح الأسعار من آخر دفعة بهذه النسبة — يمكنك تعديلها',
                                style: TextStyle(
                                  fontSize: 12,
                                  color: Colors.green.shade800,
                                ),
                              ),
                            ),
                            GestureDetector(
                              onTap: () => setState(() {
                                cartonPurchasePriceCtrl.clear();
                                cartonSalePriceCtrl.clear();
                                bagSalePriceCtrl.clear();
                                pricesSuggested = false;
                              }),
                              child: Icon(
                                Icons.close,
                                size: 16,
                                color: Colors.green.shade600,
                              ),
                            ),
                          ],
                        ),
                      ),

                    TextField(
                      controller: blendRatioCtrl,
                      decoration: InputDecoration(
                        labelText: 'نسبة الخلط (اختياري)',
                        prefixIcon: const Icon(Icons.blender),
                        hintText: existingRatios.isNotEmpty
                            ? 'اختر من الأعلى أو أكتب نسبة جديدة'
                            : 'مثال: 80/20',
                      ),
                    ),
                    const SizedBox(height: 12),
                    Row(
                      children: [
                        Expanded(
                          child: TextField(
                            controller: weightPerBagCtrl,
                            keyboardType: TextInputType.number,
                            decoration: InputDecoration(
                              labelText:
                                  '${weightLabel(selectedProductType)} *',
                              prefixIcon: const Icon(Icons.scale),
                            ),
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: TextField(
                            controller: bagsPerCartonCtrl,
                            keyboardType: TextInputType.number,
                            decoration: InputDecoration(
                              labelText:
                                  '${unitPerCartonLabel(selectedProductType)} *',
                            ),
                            onChanged: (_) => setState(() {}),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 12),
                    TextField(
                      controller: cartonsCtrl,
                      keyboardType: TextInputType.number,
                      decoration: InputDecoration(
                        labelText: quantityContainerLabel(selectedProductType),
                        prefixIcon: const Icon(Icons.inventory_2),
                      ),
                      onChanged: (_) => setState(() {}),
                    ),
                    if (totalBags > 0)
                      Padding(
                        padding: const EdgeInsets.only(top: 8),
                        child: Container(
                          padding: const EdgeInsets.all(8),
                          decoration: BoxDecoration(
                            color: Colors.blue.shade50,
                            borderRadius: BorderRadius.circular(8),
                          ),
                          child: Text(
                            'الإجمالي: $totalBags ${unitLabel(selectedProductType)} ($cartons كرتونة × $bagsPerCarton ${unitLabel(selectedProductType)})',
                            style: TextStyle(
                              fontWeight: FontWeight.bold,
                              color: Colors.blue.shade800,
                            ),
                          ),
                        ),
                      ),
                    const SizedBox(height: 16),
                    const Divider(),
                    const Text(
                      'الأسعار:',
                      style: TextStyle(
                        fontWeight: FontWeight.bold,
                        fontSize: 15,
                      ),
                    ),
                    const SizedBox(height: 8),
                    if (selectedProductType == 'كبسولات') ...[
                      Row(
                        children: [
                          Expanded(
                            child: TextField(
                              controller: cartonPurchasePriceCtrl,
                              keyboardType: TextInputType.number,
                              decoration: const InputDecoration(
                                labelText: 'سعر شراء الكرتونة الكبيرة *',
                                prefixIcon: Icon(Icons.money),
                              ),
                            ),
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: TextField(
                              controller: bagSalePriceCtrl,
                              keyboardType: TextInputType.number,
                              decoration: const InputDecoration(
                                labelText: 'سعر بيع الكرتونة الصغيرة *',
                              ),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 12),
                      TextField(
                        controller: cartonSalePriceCtrl,
                        keyboardType: TextInputType.number,
                        decoration: const InputDecoration(
                          labelText: 'سعر بيع الكرتونة الكبيرة',
                          prefixIcon: Icon(Icons.inventory_2),
                        ),
                      ),
                    ] else ...[
                      TextField(
                        controller: cartonPurchasePriceCtrl,
                        keyboardType: TextInputType.number,
                        decoration: const InputDecoration(
                          labelText: 'سعر شراء الكرتونة *',
                          prefixIcon: Icon(Icons.money),
                        ),
                      ),
                      const SizedBox(height: 12),
                      Row(
                        children: [
                          Expanded(
                            child: TextField(
                              controller: cartonSalePriceCtrl,
                              keyboardType: TextInputType.number,
                              decoration: const InputDecoration(
                                labelText: 'سعر بيع الكرتونة',
                              ),
                            ),
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: TextField(
                              controller: bagSalePriceCtrl,
                              keyboardType: TextInputType.number,
                              decoration: const InputDecoration(
                                labelText: 'سعر بيع الكيس *',
                              ),
                            ),
                          ),
                        ],
                      ),
                    ],
                    const SizedBox(height: 12),
                    TextField(
                      controller: notesCtrl,
                      decoration: const InputDecoration(
                        labelText: 'ملاحظات',
                        prefixIcon: Icon(Icons.notes),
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
              ElevatedButton.icon(
                icon: const Icon(Icons.check),
                onPressed: () async {
                  if (selectedProductId == null) {
                    if (context.mounted) context.showError('اختر منتج أولاً');
                    return;
                  }
                  final cartons = parseInt(cartonsCtrl.text.trim());
                  final bagsPerCarton = parseInt(bagsPerCartonCtrl.text.trim());
                  final weightPerBag = parseNum(weightPerBagCtrl.text.trim());
                  final cartonPrice = parseNum(
                    cartonPurchasePriceCtrl.text.trim(),
                  );
                  final bagPrice = parseNum(bagSalePriceCtrl.text.trim());
                  final cartonSalePrice =
                      parseNum(cartonSalePriceCtrl.text.trim()) ?? 0;

                  if (cartons == null ||
                      bagsPerCarton == null ||
                      weightPerBag == null ||
                      cartonPrice == null ||
                      bagPrice == null ||
                      cartons <= 0 ||
                      bagsPerCarton <= 0) {
                    if (context.mounted) {
                      context.showError(
                        'يرجى ملء جميع الحقول المطلوبة بقيم صحيحة',
                      );
                    }
                    return;
                  }

                  final totalBagsInsert = cartons * bagsPerCarton;
                  final normalizedRatio = normalizeBlendRatio(
                    blendRatioCtrl.text,
                  );
                  await db.insertBatch(
                    BatchesCompanion(
                      id: Value(const Uuid().v4()),
                      productId: Value(selectedProductId!),
                      blendRatio: Value(normalizedRatio),
                      weightPerBag: Value(weightPerBag),
                      bagsPerCarton: Value(bagsPerCarton),
                      cartonsReceived: Value(cartons),
                      cartonPurchasePrice: Value(cartonPrice),
                      cartonSalePrice: Value(cartonSalePrice),
                      bagSalePrice: Value(bagPrice),
                      quantityReceived: Value(totalBagsInsert.toDouble()),
                      quantityRemaining: Value(totalBagsInsert.toDouble()),
                      entryDate: Value(nowMillis()),
                      notes: Value(notesCtrl.text.trim()),
                    ),
                  );
                  // نشر أسعار البيع الجديدة على الدفعات النشطة بنفس (منتج + نسبة + وزن الكيس)
                  await db.propagateSalePricesToActiveBatches(
                    productId: selectedProductId!,
                    blendRatio: normalizedRatio,
                    weightPerBag: weightPerBag,
                    newBagSalePrice: bagPrice,
                    newCartonSalePrice: cartonSalePrice,
                  );
                  if (ctx.mounted) Navigator.pop(ctx);
                  if (context.mounted) {
                    context.showSuccess(
                      'تم تسجيل $totalBagsInsert ${unitLabel(selectedProductType)} ($cartons كرتونة) بنجاح ✓',
                    );
                  }
                },
                label: const Text('تسجيل'),
              ),
            ],
          );
        },
      ),
    ).then((_) {
      blendRatioCtrl.dispose();
      weightPerBagCtrl.dispose();
      bagsPerCartonCtrl.dispose();
      cartonsCtrl.dispose();
      cartonPurchasePriceCtrl.dispose();
      cartonSalePriceCtrl.dispose();
      bagSalePriceCtrl.dispose();
      notesCtrl.dispose();
    });
  }
}

// ─── Summary bar ─────────────────────────────────────────────────────────────

class _SummaryBar extends StatelessWidget {
  final NeoTheme neo;
  final int totalProducts, totalBags, outOfStock;
  const _SummaryBar({
    required this.neo,
    required this.totalProducts,
    required this.totalBags,
    required this.outOfStock,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
      decoration: BoxDecoration(
        color: neo.bg,
        borderRadius: BorderRadius.circular(16),
        boxShadow: neo.raisedShadow,
      ),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceAround,
        children: [
          _SumItem(
            label: 'منتجات',
            value: '$totalProducts',
            icon: Icons.coffee,
            color: AppColors.coffee,
            neo: neo,
          ),
          _Divider(neo: neo),
          _SumItem(
            label: 'إجمالي المخزون',
            value: '$totalBags وحدة',
            icon: Icons.inventory_2,
            color: AppColors.success,
            neo: neo,
          ),
          _Divider(neo: neo),
          _SumItem(
            label: 'نفد المخزون',
            value: '$outOfStock',
            icon: Icons.warning_amber,
            color: outOfStock > 0 ? AppColors.danger : AppColors.success,
            neo: neo,
          ),
        ],
      ),
    );
  }
}

class _Divider extends StatelessWidget {
  final NeoTheme neo;
  const _Divider({required this.neo});
  @override
  Widget build(BuildContext context) =>
      Container(width: 1, height: 36, color: neo.divider);
}

class _SumItem extends StatelessWidget {
  final String label, value;
  final IconData icon;
  final Color color;
  final NeoTheme neo;
  const _SumItem({
    required this.label,
    required this.value,
    required this.icon,
    required this.color,
    required this.neo,
  });

  @override
  Widget build(BuildContext context) => Column(
    mainAxisSize: MainAxisSize.min,
    children: [
      Icon(icon, color: color, size: 20),
      const SizedBox(height: 4),
      Text(
        value,
        style: TextStyle(
          fontWeight: FontWeight.bold,
          fontSize: 14,
          color: neo.text,
        ),
      ),
      Text(label, style: TextStyle(fontSize: 10, color: neo.textSub)),
    ],
  );
}

// ─── Stock Card ───────────────────────────────────────────────────────────────

class _StockCard extends StatelessWidget {
  final Product product;
  final String blendRatio;
  final double remaining, received;
  final int batchCount;
  final double? nextPrice;
  final double? nextCartonPrice;
  final double? profitPct;
  final double weightPerBag;
  final int bagsPerCarton;
  final NeoTheme neo;
  final bool isDark;
  final VoidCallback onAddBatch;
  final VoidCallback onShowBatches;

  const _StockCard({
    required this.product,
    required this.blendRatio,
    required this.remaining,
    required this.received,
    required this.batchCount,
    required this.neo,
    required this.isDark,
    required this.onAddBatch,
    required this.onShowBatches,
    this.nextPrice,
    this.nextCartonPrice,
    this.profitPct,
    this.weightPerBag = 0,
    this.bagsPerCarton = 0,
  });

  @override
  Widget build(BuildContext context) {
    final inStock = remaining > 0;
    final pct = received > 0 ? (remaining / received).clamp(0.0, 1.0) : 0.0;
    final stockColor = inStock
        ? (pct > 0.3 ? AppColors.success : AppColors.warning)
        : AppColors.danger;
    final totalKg = weightPerBag > 0 ? remaining * weightPerBag : 0.0;
    final totalCartons = bagsPerCarton > 0 ? remaining / bagsPerCarton : 0.0;

    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: GestureDetector(
        onTap: onShowBatches,
        child: Container(
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            color: neo.bg,
            borderRadius: BorderRadius.circular(16),
            boxShadow: neo.raisedShadow,
            border: Border.all(
              color: inStock
                  ? Colors.transparent
                  : AppColors.danger.withAlpha(80),
              width: 1.2,
            ),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // ── Row 1: name + actions ────────────────────────────────────
              Row(
                children: [
                  // أيقونة الحالة
                  Container(
                    width: 44,
                    height: 44,
                    decoration: BoxDecoration(
                      color: stockColor.withAlpha(isDark ? 40 : 25),
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: Icon(
                      inStock ? Icons.inventory_2 : Icons.inventory_2_outlined,
                      color: stockColor,
                      size: 22,
                    ),
                  ),
                  const SizedBox(width: 12),
                  // الاسم + النوع + النسبة + وزن الكيس
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          product.category,
                          style: TextStyle(
                            fontWeight: FontWeight.bold,
                            fontSize: 16,
                            color: neo.text,
                          ),
                        ),
                        const SizedBox(height: 3),
                        Wrap(
                          spacing: 6,
                          runSpacing: 4,
                          crossAxisAlignment: WrapCrossAlignment.center,
                          children: [
                            if (product.type.isNotEmpty)
                              Text(
                                product.type,
                                style: TextStyle(
                                  fontSize: 13,
                                  fontWeight: FontWeight.w600,
                                  color: neo.text,
                                ),
                              ),
                            if (blendRatio.isNotEmpty)
                              Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 8,
                                  vertical: 3,
                                ),
                                decoration: BoxDecoration(
                                  color: AppColors.coffee.withAlpha(
                                    isDark ? 60 : 35,
                                  ),
                                  borderRadius: BorderRadius.circular(6),
                                  border: Border.all(
                                    color: AppColors.coffee.withAlpha(90),
                                  ),
                                ),
                                child: Text(
                                  'نسبة: $blendRatio',
                                  style: const TextStyle(
                                    fontSize: 12,
                                    fontWeight: FontWeight.bold,
                                    color: AppColors.coffee,
                                  ),
                                ),
                              ),
                            if (weightPerBag > 0)
                              Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 8,
                                  vertical: 3,
                                ),
                                decoration: BoxDecoration(
                                  color: AppColors.info.withAlpha(
                                    isDark ? 60 : 35,
                                  ),
                                  borderRadius: BorderRadius.circular(6),
                                  border: Border.all(
                                    color: AppColors.info.withAlpha(90),
                                  ),
                                ),
                                child: Text(
                                  product.type == 'كبسولات'
                                      ? '${fmtQty(weightPerBag)} كبسولة/صغيرة'
                                      : 'وزن الكيس: ${fmtQty(weightPerBag)} كجم',
                                  style: const TextStyle(
                                    fontSize: 12,
                                    fontWeight: FontWeight.bold,
                                    color: AppColors.info,
                                  ),
                                ),
                              ),
                          ],
                        ),
                      ],
                    ),
                  ),
                  // زر إضافة دفعة
                  IconButton(
                    icon: const Icon(
                      Icons.add_circle,
                      color: AppColors.coffee,
                      size: 28,
                    ),
                    tooltip: 'إضافة دفعة شراء',
                    onPressed: onAddBatch,
                  ),
                ],
              ),

              const SizedBox(height: 14),

              // ── Row 2: الكمية + التفاصيل ─────────────────────────────────
              Row(
                children: [
                  // الكمية المتبقية — أرقام ثلاثة
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        fmtQty(remaining),
                        style: TextStyle(
                          fontSize: 28,
                          fontWeight: FontWeight.bold,
                          color: stockColor,
                        ),
                      ),
                      Text(
                        'كيس/وحدة',
                        style: TextStyle(fontSize: 11, color: neo.textSub),
                      ),
                      const SizedBox(height: 4),
                      if (totalCartons > 0)
                        Text(
                          '${fmtQty(totalCartons)} كرتونة',
                          style: TextStyle(
                            fontSize: 13,
                            fontWeight: FontWeight.w600,
                            color: neo.text,
                          ),
                        ),
                      if (totalKg > 0)
                        Text(
                          '${totalKg.toStringAsFixed(1)} كجم',
                          style: TextStyle(fontSize: 12, color: neo.textSub),
                        ),
                    ],
                  ),
                  const SizedBox(width: 20),
                  // الشريط + التفاصيل
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        ClipRRect(
                          borderRadius: BorderRadius.circular(4),
                          child: LinearProgressIndicator(
                            value: pct,
                            minHeight: 6,
                            backgroundColor: neo.divider,
                            valueColor: AlwaysStoppedAnimation(stockColor),
                          ),
                        ),
                        const SizedBox(height: 6),
                        Wrap(
                          spacing: 6,
                          runSpacing: 4,
                          children: [
                            _InfoChip(
                              label: 'مستلم',
                              value: fmtQty(received),
                              neo: neo,
                            ),
                            _InfoChip(
                              label: 'دفعات',
                              value: '$batchCount',
                              neo: neo,
                            ),
                            if (nextPrice != null)
                              _InfoChip(
                                label: 'بيع/كيس',
                                value: formatCurrency(nextPrice!),
                                neo: neo,
                                color: AppColors.info,
                              ),
                            if (nextCartonPrice != null && nextCartonPrice! > 0)
                              _InfoChip(
                                label: 'بيع/كرتونة',
                                value: formatCurrency(nextCartonPrice!),
                                neo: neo,
                                color: AppColors.warning,
                              ),
                            if (profitPct != null)
                              _InfoChip(
                                label: 'هامش الربح',
                                value: '${profitPct!.toStringAsFixed(1)}%',
                                neo: neo,
                                color: profitPct! >= 0
                                    ? const Color(0xFF00897B)
                                    : AppColors.danger,
                              ),
                          ],
                        ),
                      ],
                    ),
                  ),
                ],
              ),

              // ── Row 3: تفاصيل صغيرة اختيارية ────────────────────────────
              if (!inStock)
                const Padding(
                  padding: EdgeInsets.only(top: 10),
                  child: Row(
                    children: [
                      Icon(
                        Icons.warning_amber,
                        size: 14,
                        color: AppColors.danger,
                      ),
                      SizedBox(width: 4),
                      Text(
                        'نفد المخزون — اضغط + لإضافة دفعة جديدة',
                        style: TextStyle(fontSize: 11, color: AppColors.danger),
                      ),
                    ],
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}

class _InfoChip extends StatelessWidget {
  final String label, value;
  final NeoTheme neo;
  final Color? color;
  const _InfoChip({
    required this.label,
    required this.value,
    required this.neo,
    this.color,
  });

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
    decoration: BoxDecoration(
      color: (color ?? neo.textSub).withAlpha(20),
      borderRadius: BorderRadius.circular(6),
    ),
    child: RichText(
      text: TextSpan(
        children: [
          TextSpan(
            text: '$label: ',
            style: TextStyle(fontSize: 10, color: neo.textSub),
          ),
          TextSpan(
            text: value,
            style: TextStyle(
              fontSize: 11,
              fontWeight: FontWeight.bold,
              color: color ?? neo.text,
            ),
          ),
        ],
      ),
    ),
  );
}

// ─── Floating Action Button ───────────────────────────────────────────────────

class _PurchaseFab extends StatelessWidget {
  final NeoTheme neo;
  final VoidCallback onTap;
  const _PurchaseFab({required this.neo, required this.onTap});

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
              'إنشاء أمر شراء',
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
