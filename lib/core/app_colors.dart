import 'package:flutter/material.dart';

/// ألوان الأكسنت الثابتة للتطبيق — استخدم هذه بدلاً من كتابة الـ Color hex مباشرة
abstract final class AppColors {
  /// اللون الرئيسي للتطبيق (بني القهوة)
  static const coffee = Color(0xFF6F4E37);

  /// لون رأس الجدول في الوضع الداكن
  static const tableHeaderDark = Color(0xFF252A3D);

  // ── Status colors ──────────────────────────────────────────────────────────
  static const success = Color(0xFF43A047);
  static const danger = Color(0xFFE53935);
  static const warning = Color(0xFFFB8C00);
  static const info = Color(0xFF1E88E5);
}
