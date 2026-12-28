import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

/// Standard table border with vertical dividers between columns
TableBorder tableBorder({Color? borderColor}) {
  final c = borderColor ?? Colors.grey.shade300;
  return TableBorder(
    horizontalInside: BorderSide(color: c, width: 0.5),
    verticalInside: BorderSide(color: c, width: 0.5),
    top: BorderSide(color: c, width: 0.5),
    bottom: BorderSide(color: c, width: 0.5),
    left: BorderSide(color: c, width: 0.5),
    right: BorderSide(color: c, width: 0.5),
  );
}

/// Centered DataCell with a widget
DataCell cCell(Widget child) => DataCell(Center(child: child));

/// Centered DataCell with text
DataCell cCellText(String text, {TextStyle? style}) => DataCell(
  Center(
    child: Text(text, style: style, textAlign: TextAlign.center),
  ),
);

/// Centered DataColumn header
DataColumn cCol(String label, {bool numeric = false}) => DataColumn(
  label: Expanded(
    child: Text(
      label,
      textAlign: TextAlign.center,
      style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 12),
    ),
  ),
  numeric: numeric,
);

String formatCurrency(double amount) {
  return NumberFormat.currency(
    locale: 'ar_EG',
    symbol: 'ج.م',
    decimalDigits: 2,
  ).format(amount);
}

String formatDate(int millis) {
  final dt = DateTime.fromMillisecondsSinceEpoch(millis);
  return DateFormat('yyyy/MM/dd - HH:mm', 'ar').format(dt);
}

String formatDateShort(int millis) {
  final dt = DateTime.fromMillisecondsSinceEpoch(millis);
  return DateFormat('yyyy/MM/dd', 'ar').format(dt);
}

int nowMillis() => DateTime.now().millisecondsSinceEpoch;

/// Format a quantity — show as int if whole, otherwise 1 decimal
String fmtQty(double v) =>
    v == v.roundToDouble() ? v.toInt().toString() : v.toStringAsFixed(1);

/// تحويل الأرقام العربية والفاصلة العربية إلى صيغة قابلة للقراءة بواسطة double.tryParse
String _normalizeNumberString(String s) {
  const arabic = ['٠', '١', '٢', '٣', '٤', '٥', '٦', '٧', '٨', '٩'];
  const persian = ['۰', '۱', '۲', '۳', '۴', '۵', '۶', '۷', '۸', '۹'];
  var out = s.trim();
  for (var i = 0; i < 10; i++) {
    out = out.replaceAll(arabic[i], '$i').replaceAll(persian[i], '$i');
  }
  // استبدال الفاصلة العربية والعادية بنقطة عشرية
  out = out.replaceAll('٫', '.').replaceAll('،', '.').replaceAll(',', '.');
  // إزالة المسافات
  out = out.replaceAll(RegExp(r'\s+'), '');
  return out;
}

/// Parse a number from user input — accepts Arabic digits, comma/dot decimal separators
double? parseNum(String? s) {
  if (s == null) return null;
  return double.tryParse(_normalizeNumberString(s));
}

/// Same as parseNum but returns int
int? parseInt(String? s) {
  if (s == null) return null;
  return int.tryParse(_normalizeNumberString(s));
}

/// Unit label (the sellable unit) based on product type
String unitLabel(String productType) {
  if (productType == 'كبسولات') return 'كرتونة صغيرة';
  return 'كيس'; // حب + مطحون = كيس
}

/// "units per container" label for purchase form
String unitPerCartonLabel(String productType) {
  if (productType == 'كبسولات') return 'كراتين صغيرة/كرتونة كبيرة';
  return 'أكياس/كرتونة'; // حب + مطحون
}

/// The container label for purchase quantity
String quantityContainerLabel(String productType) {
  if (productType == 'كبسولات') return 'عدد الكراتين الكبيرة *';
  return 'عدد الكراتين المستلمة *'; // حب + مطحون
}

/// Normalize blend ratio so "70/30", "70-30", "70 - 30", "70 :30" all become "70-30"
String normalizeBlendRatio(String raw) {
  var s = raw.trim();
  // Replace common separators with "-"
  s = s.replaceAll(RegExp(r'[\s]*[/:\\–—]+[\s]*'), '-');
  // Collapse multiple dashes
  s = s.replaceAll(RegExp(r'-{2,}'), '-');
  return s;
}

/// Weight label based on product type
String weightLabel(String productType) {
  if (productType == 'كبسولات') return 'عدد الكبسولات في الكرتونة الصغيرة';
  return 'وزن الكيس (كجم)'; // حب + مطحون
}
