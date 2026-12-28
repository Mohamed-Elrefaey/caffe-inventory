import 'package:flutter/material.dart';

import '../../core/neo_theme.dart';

/// حالة الفراغ الموحّدة — تستبدل كل الـ Column(icon, text, subtitle) المكررة
class AppEmptyState extends StatelessWidget {
  final IconData icon;
  final String title;
  final String? subtitle;
  final NeoTheme neo;

  const AppEmptyState({
    super.key,
    required this.icon,
    required this.title,
    required this.neo,
    this.subtitle,
  });

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 80, color: neo.textSub),
          const SizedBox(height: 16),
          Text(title, style: TextStyle(fontSize: 18, color: neo.text)),
          if (subtitle != null) ...[
            const SizedBox(height: 8),
            Text(subtitle!, style: TextStyle(color: neo.textSub)),
          ],
        ],
      ),
    );
  }
}
