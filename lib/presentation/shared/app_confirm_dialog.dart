import 'package:flutter/material.dart';

/// Dialog تأكيد الحذف الموحّد — يستبدل كل _confirmDelete المكررة
///
/// مثال:
/// ```dart
/// final ok = await showConfirmDialog(
///   context,
///   title: 'حذف العميل',
///   content: 'هل أنت متأكد من حذف "${c.name}"؟',
/// );
/// if (ok) { ... }
/// ```
Future<bool> showConfirmDialog(
  BuildContext context, {
  required String title,
  required String content,
  String confirmLabel = 'حذف',
  String cancelLabel = 'إلغاء',
  Color confirmColor = Colors.red,
}) async {
  final result = await showDialog<bool>(
    context: context,
    builder: (ctx) => AlertDialog(
      title: Text(title),
      content: Text(content),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(ctx, false),
          child: Text(cancelLabel),
        ),
        ElevatedButton(
          style: ElevatedButton.styleFrom(backgroundColor: confirmColor),
          onPressed: () => Navigator.pop(ctx, true),
          child: Text(
            confirmLabel,
            style: const TextStyle(color: Colors.white),
          ),
        ),
      ],
    ),
  );
  return result == true;
}
