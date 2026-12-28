import 'package:flutter/material.dart';

import '../../core/neo_theme.dart';

/// Chip ملون موحّد يستبدل: _statusBadge / _balanceBadge / _chip / _stockChip / _stockBadge / _typeBadge
/// في كل شاشات التطبيق.
///
/// مثال:
/// ```dart
/// AppStatusChip(label: 'متوفر',  color: Colors.green, neo: neo)
/// AppStatusChip(label: '٥٠٠ ج.م', color: Colors.red,   neo: neo)
/// ```
class AppStatusChip extends StatelessWidget {
  final String label;
  final Color color;
  final NeoTheme neo;
  final double fontSize;
  final IconData? icon;

  const AppStatusChip({
    super.key,
    required this.label,
    required this.color,
    required this.neo,
    this.fontSize = 12,
    this.icon,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(
        color: color.withAlpha(neo.isDark ? 45 : 30),
        borderRadius: BorderRadius.circular(12),
      ),
      child: icon != null
          ? Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(icon, size: fontSize + 2, color: _fg),
                const SizedBox(width: 4),
                Text(label, style: _style),
              ],
            )
          : Text(label, style: _style),
    );
  }

  Color get _fg => neo.isDark ? color.withAlpha(220) : _darken(color);

  TextStyle get _style =>
      TextStyle(fontSize: fontSize, fontWeight: FontWeight.bold, color: _fg);

  /// تُعيد نسخة أغمق من اللون لوضع Light
  Color _darken(Color c) {
    final hsl = HSLColor.fromColor(c);
    return hsl.withLightness((hsl.lightness - 0.15).clamp(0.0, 1.0)).toColor();
  }
}

/// نسخة مخصصة لحالة المخزون (متوفر / قليل / نفد)
class StockStatusChip extends StatelessWidget {
  final double qty;
  final NeoTheme neo;
  const StockStatusChip({super.key, required this.qty, required this.neo});

  @override
  Widget build(BuildContext context) {
    final Color color;
    final String label;
    if (qty > 10) {
      color = Colors.green;
      label = 'متوفر';
    } else if (qty > 0) {
      color = Colors.orange;
      label = 'مخزون قليل';
    } else {
      color = Colors.red;
      label = 'نفد';
    }
    return AppStatusChip(label: label, color: color, neo: neo);
  }
}

/// نسخة مخصصة لرصيد العميل (مسدد / مبلغ مستحق)
class BalanceChip extends StatelessWidget {
  final double balance;
  final NeoTheme neo;
  final String Function(double) formatter;
  const BalanceChip({
    super.key,
    required this.balance,
    required this.neo,
    required this.formatter,
  });

  @override
  Widget build(BuildContext context) {
    if (balance <= 0) {
      return AppStatusChip(label: 'مسدد', color: Colors.green, neo: neo);
    }
    return AppStatusChip(
      label: formatter(balance),
      color: Colors.red,
      neo: neo,
    );
  }
}

/// نسخة مخصصة لنوع المنتج (حب / مطحون / كبسولات)
class ProductTypeChip extends StatelessWidget {
  final String type;
  final NeoTheme neo;
  const ProductTypeChip({super.key, required this.type, required this.neo});

  @override
  Widget build(BuildContext context) {
    final Color color;
    final IconData icon;
    switch (type) {
      case 'حب':
        color = Colors.brown;
        icon = Icons.grain;
      case 'كبسولات':
        color = Colors.teal;
        icon = Icons.medication_outlined;
      default:
        color = Colors.orange;
        icon = Icons.coffee;
    }
    return AppStatusChip(label: type, color: color, neo: neo, icon: icon);
  }
}
