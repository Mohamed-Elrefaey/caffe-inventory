import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:drift/drift.dart' show Value;
import 'package:uuid/uuid.dart';

import '../../core/neo_theme.dart';
import '../../core/app_colors.dart';
import '../../core/providers.dart';
import '../../core/utils.dart';
import '../../data/database/app_database.dart';
import '../purchases/batches_provider.dart';
import '../purchases/purchases_screen.dart';
import '../shared/widgets.dart';
import 'products_provider.dart';

class ProductsScreen extends ConsumerWidget {
  const ProductsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final productsAsync = ref.watch(productsProvider);
    final db = ref.watch(databaseProvider);
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final neo = NeoTheme(isDark);

    return AppScreenLayout(
      title: 'إدارة المنتجات',
      neo: neo,
      countLabel: productsAsync.maybeWhen(
        data: (p) => '${p.length} منتج',
        orElse: () => null,
      ),
      actions: [
        AppHeaderButton(
          label: 'إضافة منتج',
          icon: Icons.add,
          onTap: () => _showProductDialog(context, ref),
          neo: neo,
        ),
      ],
      body: productsAsync.when(
        loading: () => const AppLoading(),
        error: (e, _) => Center(child: Text('خطأ: $e')),
        data: (products) {
          if (products.isEmpty) {
            return AppEmptyState(
              icon: Icons.coffee_outlined,
              title: 'لا توجد منتجات بعد',
              subtitle: 'اضغط + لإضافة منتج جديد',
              neo: neo,
            );
          }

          final grouped = <String, List<Product>>{};
          for (final p in products) {
            grouped.putIfAbsent(p.category, () => []).add(p);
          }
          final categories = grouped.keys.toList();

          return ListView.builder(
            padding: const EdgeInsets.all(14),
            itemCount: categories.length,
            itemBuilder: (context, i) {
              final cat = categories[i];
              final catProducts = grouped[cat]!;
              return Padding(
                padding: const EdgeInsets.only(bottom: 12),
                child: Container(
                  decoration: neo.raisedBox(radius: 16),
                  child: Theme(
                    data: Theme.of(context).copyWith(dividerColor: neo.divider),
                    child: ExpansionTile(
                      initiallyExpanded: true,
                      backgroundColor: Colors.transparent,
                      collapsedBackgroundColor: Colors.transparent,
                      shape: const Border(),
                      collapsedShape: const Border(),
                      tilePadding: const EdgeInsets.symmetric(
                        horizontal: 16,
                        vertical: 4,
                      ),
                      leading: Container(
                        width: 38,
                        height: 38,
                        decoration: BoxDecoration(
                          color: AppColors.coffee.withAlpha(isDark ? 40 : 20),
                          shape: BoxShape.circle,
                        ),
                        child: const Icon(
                          Icons.coffee,
                          color: AppColors.coffee,
                          size: 20,
                        ),
                      ),
                      title: Text(
                        cat,
                        style: TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.bold,
                          color: neo.text,
                        ),
                      ),
                      subtitle: FutureBuilder<List<List<Batche>>>(
                        future: Future.wait(
                          catProducts.map((p) => db.getBatchesForProduct(p.id)),
                        ),
                        builder: (ctx, snap) {
                          if (!snap.hasData) return const Text('...');
                          final all = snap.data!.expand((b) => b).toList();
                          final bags = all.fold<double>(
                            0,
                            (s, b) => s + b.quantityRemaining,
                          );
                          final kg = all.fold<double>(
                            0,
                            (s, b) => s + b.quantityRemaining * b.weightPerBag,
                          );
                          return Text(
                            '${catProducts.length} أنواع • ${fmtQty(bags)} وحدة • ${kg.toStringAsFixed(1)} كجم',
                            style: TextStyle(fontSize: 11, color: neo.textSub),
                          );
                        },
                      ),
                      children: [
                        Container(height: 1, color: neo.divider),
                        ...catProducts.map(
                          (p) => _TypeSection(
                            product: p,
                            db: db,
                            neo: neo,
                            onDetails: () =>
                                _showProductDetails(context, ref, p, neo),
                            onEdit: () =>
                                _showProductDialog(context, ref, existing: p),
                            onDelete: () => _confirmDelete(context, ref, p),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              );
            },
          );
        },
      ),
    );
  }

  // ── Actions ──────────────────────────────────────────────────────────────

  void _confirmDelete(BuildContext context, WidgetRef ref, Product p) async {
    final db = ref.read(databaseProvider);
    final stock = await db.getTotalStockForProduct(p.id);
    if (!context.mounted) return;

    final hasStock = stock > 0;
    final ok = await showConfirmDialog(
      context,
      title: hasStock ? '⚠️ المنتج يحتوي على كمية في المخزن!' : 'حذف المنتج',
      content: hasStock
          ? 'المنتج "${p.category} - ${p.type}" لسه فيه ${fmtQty(stock)} وحدة في المخزن.\n\n'
                'هل تريد حذف المنتج مع الكمية والدفعات؟\n\n'
                '✓ أوامر البيع القديمة ستبقى محفوظة كما هي (لن تُحذف).'
          : 'هل أنت متأكد من حذف "${p.category} - ${p.type}"؟\n\n'
                '✓ أوامر البيع القديمة ستبقى محفوظة.',
      confirmLabel: hasStock ? 'حذف مع الكمية' : 'حذف',
    );
    if (ok && context.mounted) {
      await db.forceDeleteProduct(p.id);
      if (context.mounted) context.showSuccess('تم حذف المنتج ✓');
    }
  }

  void _showProductDetails(
    BuildContext context,
    WidgetRef ref,
    Product product,
    NeoTheme neo,
  ) {
    final db = ref.read(databaseProvider);
    showDialog(
      context: context,
      builder: (ctx) => Dialog(
        backgroundColor: neo.bg,
        child: ConstrainedBox(
          constraints: BoxConstraints(
            maxWidth: 900,
            maxHeight: MediaQuery.of(context).size.height * 0.85,
          ),
          child: Padding(
            padding: const EdgeInsets.all(20),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Row(
                  children: [
                    NeoIconBadge(
                      icon: Icons.coffee,
                      color: AppColors.coffee,
                      neo: neo,
                      size: 36,
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Text(
                        '${product.category} - ${product.type}',
                        style: TextStyle(
                          fontSize: 18,
                          fontWeight: FontWeight.bold,
                          color: neo.text,
                        ),
                      ),
                    ),
                    IconButton(
                      icon: Icon(Icons.close, color: neo.textSub),
                      onPressed: () => Navigator.pop(ctx),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                Container(height: 1, color: neo.divider),
                const SizedBox(height: 12),
                Expanded(
                  child: FutureBuilder<List<Batche>>(
                    future: db.getBatchesForProduct(product.id),
                    builder: (ctx, snap) {
                      final batches = snap.data ?? [];
                      if (batches.isEmpty) {
                        return Center(
                          child: Text(
                            'لا توجد دفعات',
                            style: TextStyle(color: neo.textSub),
                          ),
                        );
                      }
                      final grouped = <String, List<Batche>>{};
                      for (final b in batches) {
                        grouped
                            .putIfAbsent(
                              b.blendRatio.isEmpty
                                  ? '(بدون نسبة)'
                                  : b.blendRatio,
                              () => [],
                            )
                            .add(b);
                      }
                      final isCaps = product.type == 'كبسولات';
                      final unitLbl = isCaps ? 'كرتونة صغيرة' : 'وحدة';
                      final weightColLbl = isCaps
                          ? 'كبسولات/صغيرة'
                          : 'وزن الكيس';
                      final perCartonLbl = isCaps
                          ? 'صغيرة/كبيرة'
                          : 'أكياس/كرتونة';
                      final cartonsColLbl = isCaps ? 'كراتين كبيرة' : 'كراتين';
                      final buyColLbl = isCaps
                          ? 'شراء/كرتونة كبيرة'
                          : 'شراء/كرتونة';
                      final sellColLbl = isCaps
                          ? 'بيع/كرتونة صغيرة'
                          : 'بيع/كيس';
                      return SingleChildScrollView(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            Container(
                              padding: const EdgeInsets.all(12),
                              decoration: neo.insetBox(radius: 12),
                              child: Row(
                                mainAxisAlignment:
                                    MainAxisAlignment.spaceAround,
                                children: [
                                  _stat(
                                    neo,
                                    'المخزون',
                                    '${fmtQty(batches.fold<double>(0, (s, b) => s + b.quantityRemaining))} $unitLbl',
                                  ),
                                  if (!isCaps)
                                    _stat(
                                      neo,
                                      'بالكيلو',
                                      '${batches.fold<double>(0, (s, b) => s + b.quantityRemaining * b.weightPerBag).toStringAsFixed(1)} كجم',
                                    )
                                  else
                                    _stat(
                                      neo,
                                      'إجمالي الكبسولات',
                                      fmtQty(
                                        batches.fold<double>(
                                          0,
                                          (s, b) =>
                                              s +
                                              b.quantityRemaining *
                                                  b.weightPerBag,
                                        ),
                                      ),
                                    ),
                                  _stat(
                                    neo,
                                    'مباع',
                                    '${fmtQty(batches.fold<double>(0, (s, b) => s + (b.quantityReceived - b.quantityRemaining)))} $unitLbl',
                                  ),
                                  _stat(neo, 'دفعات', '${batches.length}'),
                                ],
                              ),
                            ),
                            const SizedBox(height: 12),
                            ...grouped.entries.map(
                              (e) => Padding(
                                padding: const EdgeInsets.only(bottom: 10),
                                child: Container(
                                  padding: const EdgeInsets.all(12),
                                  decoration: neo.raisedBox(radius: 12),
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.stretch,
                                    children: [
                                      Text(
                                        'نسبة: ${e.key}',
                                        style: TextStyle(
                                          fontWeight: FontWeight.bold,
                                          color: neo.text,
                                        ),
                                      ),
                                      const SizedBox(height: 8),
                                      SingleChildScrollView(
                                        scrollDirection: Axis.horizontal,
                                        child: DataTable(
                                          border: tableBorder(),
                                          columnSpacing: 12,
                                          dataRowMinHeight: 32,
                                          dataRowMaxHeight: 38,
                                          headingRowHeight: 36,
                                          columns: [
                                            cCol('التاريخ'),
                                            cCol(weightColLbl),
                                            cCol(perCartonLbl),
                                            cCol(cartonsColLbl),
                                            cCol('متبقي ($unitLbl)'),
                                            cCol(buyColLbl),
                                            cCol(sellColLbl),
                                          ],
                                          rows: e.value
                                              .map(
                                                (b) => DataRow(
                                                  cells: [
                                                    cCellText(
                                                      formatDateShort(
                                                        b.entryDate,
                                                      ),
                                                    ),
                                                    cCellText(
                                                      isCaps
                                                          ? '${fmtQty(b.weightPerBag)} كبسولة'
                                                          : '${b.weightPerBag} كجم',
                                                    ),
                                                    cCellText(
                                                      '${b.bagsPerCarton}',
                                                    ),
                                                    cCellText(
                                                      '${b.cartonsReceived}',
                                                    ),
                                                    cCellText(
                                                      fmtQty(
                                                        b.quantityRemaining,
                                                      ),
                                                      style: TextStyle(
                                                        fontWeight:
                                                            FontWeight.bold,
                                                        color:
                                                            b.quantityRemaining >
                                                                0
                                                            ? Colors.green
                                                            : Colors.red,
                                                      ),
                                                    ),
                                                    cCellText(
                                                      formatCurrency(
                                                        b.cartonPurchasePrice,
                                                      ),
                                                    ),
                                                    cCellText(
                                                      formatCurrency(
                                                        b.bagSalePrice,
                                                      ),
                                                    ),
                                                  ],
                                                ),
                                              )
                                              .toList(),
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              ),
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
        ),
      ),
    );
  }

  Widget _stat(NeoTheme neo, String label, String value) => Column(
    children: [
      Text(
        value,
        style: TextStyle(
          fontSize: 14,
          fontWeight: FontWeight.bold,
          color: neo.text,
        ),
      ),
      const SizedBox(height: 2),
      Text(label, style: TextStyle(fontSize: 10, color: neo.textSub)),
    ],
  );

  void _showProductDialog(
    BuildContext context,
    WidgetRef ref, {
    Product? existing,
  }) {
    final categoryCtrl = TextEditingController(text: existing?.category ?? '');
    String selectedType = existing?.type ?? 'حب';

    showDialog(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setState) => AlertDialog(
          title: Text(existing == null ? 'إضافة منتج جديد' : 'تعديل المنتج'),
          content: SizedBox(
            width: 400,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                FutureBuilder<List<Product>>(
                  future: ref.read(databaseProvider).getAllProducts(),
                  builder: (ctx, snap) {
                    final categories = (snap.data ?? [])
                        .map((p) => p.category)
                        .toSet()
                        .toList();
                    return Autocomplete<String>(
                      initialValue: categoryCtrl.value,
                      optionsBuilder: (tv) => categories.where(
                        (c) => c.toLowerCase().contains(tv.text.toLowerCase()),
                      ),
                      onSelected: (v) => categoryCtrl.text = v,
                      fieldViewBuilder: (ctx, textCtrl, focusNode, _) {
                        textCtrl.addListener(
                          () => categoryCtrl.text = textCtrl.text,
                        );
                        if (existing != null && textCtrl.text.isEmpty) {
                          textCtrl.text = existing.category;
                        }
                        return TextField(
                          controller: textCtrl,
                          focusNode: focusNode,
                          decoration: InputDecoration(
                            labelText: 'الصنف *',
                            prefixIcon: const Icon(Icons.category),
                            hintText: categories.isEmpty
                                ? 'مثال: كولومبي'
                                : 'اختر أو اكتب صنف جديد',
                            helperText: categories.isNotEmpty
                                ? 'الموجودة: ${categories.join("، ")}'
                                : null,
                          ),
                        );
                      },
                    );
                  },
                ),
                const SizedBox(height: 16),
                const Align(
                  alignment: Alignment.centerRight,
                  child: Text(
                    'النوع *',
                    style: TextStyle(fontWeight: FontWeight.bold),
                  ),
                ),
                const SizedBox(height: 8),
                SegmentedButton<String>(
                  segments: const [
                    ButtonSegment(
                      value: 'حب',
                      label: Text('حب'),
                      icon: Icon(Icons.grain),
                    ),
                    ButtonSegment(
                      value: 'مطحون',
                      label: Text('مطحون'),
                      icon: Icon(Icons.coffee),
                    ),
                    ButtonSegment(
                      value: 'كبسولات',
                      label: Text('كبسولات'),
                      icon: Icon(Icons.medication_outlined),
                    ),
                  ],
                  selected: {selectedType},
                  onSelectionChanged: (v) =>
                      setState(() => selectedType = v.first),
                ),
              ],
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx),
              child: const Text('إلغاء'),
            ),
            ElevatedButton(
              onPressed: () async {
                if (categoryCtrl.text.isEmpty) {
                  if (context.mounted) context.showError('الصنف مطلوب');
                  return;
                }
                final db = ref.read(databaseProvider);
                final dup = await db.getProductByCategoryAndType(
                  category: categoryCtrl.text.trim(),
                  type: selectedType,
                );
                if (dup != null && dup.id != existing?.id) {
                  if (context.mounted) {
                    context.showError('هذا المنتج موجود بالفعل!');
                  }
                  return;
                }
                final id = existing?.id ?? const Uuid().v4();
                final entry = ProductsCompanion(
                  id: Value(id),
                  category: Value(categoryCtrl.text.trim()),
                  type: Value(selectedType),
                  createdAt: Value(existing?.createdAt ?? nowMillis()),
                );
                if (existing == null) {
                  await db.insertProduct(entry);
                } else {
                  await db.updateProduct(entry);
                }
                if (ctx.mounted) Navigator.pop(ctx);
              },
              child: Text(existing == null ? 'إضافة' : 'حفظ'),
            ),
          ],
        ),
      ),
    ).then((_) => categoryCtrl.dispose());
  }
}

// ── _TypeSection ────────────────────��───────────────────────────��────────────

class _TypeSection extends ConsumerWidget {
  final Product product;
  final AppDatabase db;
  final NeoTheme neo;
  final VoidCallback onDetails, onEdit, onDelete;

  const _TypeSection({
    required this.product,
    required this.db,
    required this.neo,
    required this.onDetails,
    required this.onEdit,
    required this.onDelete,
  });

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    // Watch batches so we rebuild after edits/inserts/deletes
    ref.watch(batchesProvider);
    return FutureBuilder<List<Batche>>(
      future: db.getBatchesForProduct(product.id),
      builder: (ctx, snap) {
        final batches = snap.data ?? [];
        final totalBags = batches.fold<double>(
          0,
          (s, b) => s + b.quantityRemaining,
        );
        final totalKg = batches.fold<double>(
          0,
          (s, b) => s + b.quantityRemaining * b.weightPerBag,
        );
        final unit = unitLabel(product.type);
        final isCaps = product.type == 'كبسولات';
        final bigCartonLbl = isCaps ? 'كرتونة كبيرة' : 'كرتونة';

        // Group variants by (blendRatio, weightPerBag)
        final variantMap = <String, List<Batche>>{};
        for (final b in batches) {
          variantMap
              .putIfAbsent(
                '${normalizeBlendRatio(b.blendRatio)}||${b.weightPerBag}',
                () => [],
              )
              .add(b);
        }
        final sortedVariants = variantMap.entries.toList()
          ..sort(
            (a, b) =>
                a.value.first.blendRatio.compareTo(b.value.first.blendRatio),
          );

        return Theme(
          data: Theme.of(context).copyWith(dividerColor: neo.divider),
          child: ExpansionTile(
            tilePadding: const EdgeInsets.symmetric(horizontal: 16),
            backgroundColor: Colors.transparent,
            collapsedBackgroundColor: Colors.transparent,
            shape: const Border(),
            collapsedShape: const Border(),
            leading: ProductTypeChip(type: product.type, neo: neo),
            title: Text(
              product.type,
              style: TextStyle(fontWeight: FontWeight.bold, color: neo.text),
            ),
            subtitle: Text(
              isCaps
                  ? '${fmtQty(totalBags)} $unit  •  ${fmtQty(totalKg)} كبسولة  •  ${batches.length} دفعات'
                  : '${fmtQty(totalBags)} $unit  •  ${totalKg.toStringAsFixed(1)} كجم  •  ${batches.length} دفعات',
              style: TextStyle(fontSize: 11, color: neo.textSub),
            ),
            trailing: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                IconButton(
                  icon: const Icon(
                    Icons.visibility,
                    color: Color(0xFF1E88E5),
                    size: 18,
                  ),
                  onPressed: onDetails,
                ),
                IconButton(
                  icon: const Icon(
                    Icons.edit,
                    color: Color(0xFFFB8C00),
                    size: 18,
                  ),
                  onPressed: onEdit,
                ),
                IconButton(
                  icon: const Icon(
                    Icons.delete,
                    color: Color(0xFFE53935),
                    size: 18,
                  ),
                  onPressed: onDelete,
                ),
                Icon(Icons.expand_more, color: neo.textSub),
              ],
            ),
            children: [
              Container(height: 1, color: neo.divider),
              if (variantMap.isEmpty)
                Padding(
                  padding: const EdgeInsets.all(16),
                  child: Text(
                    'لا توجد دفعات مسجلة',
                    style: TextStyle(color: neo.textSub),
                  ),
                )
              else
                Padding(
                  padding: const EdgeInsets.all(12),
                  child: SingleChildScrollView(
                    scrollDirection: Axis.horizontal,
                    child: DataTable(
                      border: tableBorder(),
                      columnSpacing: 14,
                      dataRowMinHeight: 34,
                      dataRowMaxHeight: 40,
                      headingRowHeight: 38,
                      headingRowColor: WidgetStateProperty.all(
                        AppColors.coffee.withAlpha(15),
                      ),
                      columns: [
                        cCol('النسبة'),
                        cCol(bigCartonLbl),
                        cCol('$unit/$bigCartonLbl'),
                        cCol('إجمالي ($unit)'),
                        cCol(isCaps ? 'كبسولات/$unit' : 'وزن ال$unit'),
                        cCol('شراء/$unit'),
                        cCol('بيع/$unit'),
                        cCol('شراء/$bigCartonLbl'),
                        cCol('بيع/$bigCartonLbl'),
                        cCol('هامش'),
                        cCol('دفعات'),
                        cCol('الحالة'),
                        cCol('إجراءات'),
                      ],
                      rows: sortedVariants.map((entry) {
                        final vb = entry.value;
                        final blendRatio = vb.first.blendRatio;
                        final weightPerBag = vb.first.weightPerBag;
                        final bagsPerCarton = vb.first.bagsPerCarton;
                        final vBags = vb.fold<double>(
                          0,
                          (s, b) => s + b.quantityRemaining,
                        );
                        final vCartons = bagsPerCarton > 0
                            ? vBags / bagsPerCarton
                            : 0.0;
                        final active =
                            vb.where((b) => b.quantityRemaining > 0).toList()
                              ..sort(
                                (a, b) => a.entryDate.compareTo(b.entryDate),
                              );
                        final fifoB = active.isNotEmpty
                            ? active.first
                            : vb.last;
                        final bagPurchasePrice = fifoB.bagsPerCarton > 0
                            ? fifoB.cartonPurchasePrice / fifoB.bagsPerCarton
                            : 0.0;
                        final margin = bagPurchasePrice > 0
                            ? (fifoB.bagSalePrice - bagPurchasePrice) /
                                  bagPurchasePrice *
                                  100
                            : 0.0;

                        return DataRow(
                          cells: [
                            cCell(
                              Text(
                                blendRatio.isEmpty ? '-' : blendRatio,
                                style: const TextStyle(
                                  fontWeight: FontWeight.bold,
                                  color: Color(0xFF5E35B1),
                                ),
                              ),
                            ),
                            cCellText(
                              vCartons.toStringAsFixed(
                                vCartons == vCartons.roundToDouble() ? 0 : 1,
                              ),
                            ),
                            cCellText('$bagsPerCarton'),
                            cCell(
                              AppStatusChip(
                                label: fmtQty(vBags),
                                color: vBags > 0 ? Colors.green : Colors.red,
                                neo: neo,
                              ),
                            ),
                            cCellText(
                              isCaps
                                  ? '${fmtQty(weightPerBag)} كبسولة'
                                  : '$weightPerBag كجم',
                            ),
                            cCellText(formatCurrency(bagPurchasePrice)),
                            cCellText(formatCurrency(fifoB.bagSalePrice)),
                            cCellText(
                              formatCurrency(fifoB.cartonPurchasePrice),
                            ),
                            cCellText(
                              fifoB.cartonSalePrice > 0
                                  ? formatCurrency(fifoB.cartonSalePrice)
                                  : '-',
                            ),
                            cCell(
                              AppStatusChip(
                                label: '${margin.toStringAsFixed(1)}%',
                                color: margin >= 20
                                    ? Colors.green
                                    : margin >= 0
                                    ? Colors.orange
                                    : Colors.red,
                                neo: neo,
                              ),
                            ),
                            cCellText('${vb.length}'),
                            cCell(StockStatusChip(qty: vBags, neo: neo)),
                            cCell(
                              Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  IconButton(
                                    icon: const Icon(
                                      Icons.edit,
                                      color: Color(0xFFFB8C00),
                                      size: 18,
                                    ),
                                    tooltip: 'تعديل الأسعار والكمية',
                                    padding: EdgeInsets.zero,
                                    constraints: const BoxConstraints(
                                      minWidth: 30,
                                      minHeight: 30,
                                    ),
                                    onPressed: () =>
                                        _editVariant(context, ref, vb, neo),
                                  ),
                                ],
                              ),
                            ),
                          ],
                        );
                      }).toList(),
                    ),
                  ),
                ),
            ],
          ),
        );
      },
    );
  }

  // فتح دايلوج التعديل للدفعة (FIFO — الأقدم النشطة، أو الأخيرة لو مافيش نشطة)
  void _editVariant(
    BuildContext context,
    WidgetRef ref,
    List<Batche> vb,
    NeoTheme neo,
  ) {
    final active = vb.where((b) => b.quantityRemaining > 0).toList()
      ..sort((a, b) => a.entryDate.compareTo(b.entryDate));
    final targetBatch = active.isNotEmpty ? active.first : vb.last;
    PurchasesScreen.showEditBatchDialog(context, ref, targetBatch, neo);
  }
}
