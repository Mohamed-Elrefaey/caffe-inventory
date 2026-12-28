import 'package:flutter/material.dart';

import '../../core/neo_theme.dart';
import '../../core/app_colors.dart';
import '../../core/utils.dart';

/// Wrapper موحّد للـ DataTable داخل NeoBox مع Scroll أفقي وعمودي اختياري.
/// يستبدل نمط: Padding → NeoBox → SizedBox → SingleChildScrollView → DataTable
/// المكرر في كل شاشة.
class AppDataTable extends StatelessWidget {
  final List<DataColumn> columns;
  final List<DataRow> rows;
  final NeoTheme neo;
  final bool scrollVertical;
  final double columnSpacing;

  const AppDataTable({
    super.key,
    required this.columns,
    required this.rows,
    required this.neo,
    this.scrollVertical = false,
    this.columnSpacing = 20,
  });

  @override
  Widget build(BuildContext context) {
    final table = DataTable(
      border: tableBorder(borderColor: neo.divider),
      headingRowColor: WidgetStateProperty.all(_headerColor),
      dataRowColor: WidgetStateProperty.resolveWith((_) => neo.bg),
      columnSpacing: columnSpacing,
      columns: columns,
      rows: rows,
    );

    Widget content = SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      child: scrollVertical ? SingleChildScrollView(child: table) : table,
    );

    return Padding(
      padding: const EdgeInsets.all(16),
      child: Container(
        width: double.infinity,
        decoration: BoxDecoration(
          color: neo.bg,
          borderRadius: BorderRadius.circular(14),
          boxShadow: neo.raisedShadow,
        ),
        child: ClipRRect(
          borderRadius: BorderRadius.circular(14),
          child: content,
        ),
      ),
    );
  }

  Color get _headerColor =>
      neo.isDark ? AppColors.tableHeaderDark : Colors.brown.shade50;
}
