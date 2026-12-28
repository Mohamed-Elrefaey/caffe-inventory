import 'package:flutter/material.dart';

/// دوال مساعدة موحّدة لعرض Snackbar بدلاً من كتابة
/// `ScaffoldMessenger.of(context).showSnackBar(SnackBar(...))` في كل مكان
extension AppSnackbar on BuildContext {
  void showSuccess(String msg) => _show(msg, Colors.green.shade700);
  void showError(String msg) => _show(msg, Colors.red.shade700);
  void showInfo(String msg) => _show(msg, Colors.blueGrey.shade700);

  void _show(String msg, Color bg) {
    ScaffoldMessenger.of(this).showSnackBar(
      SnackBar(
        content: Text(msg),
        backgroundColor: bg,
        behavior: SnackBarBehavior.floating,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
        margin: const EdgeInsets.all(12),
        duration: const Duration(seconds: 3),
      ),
    );
  }
}
