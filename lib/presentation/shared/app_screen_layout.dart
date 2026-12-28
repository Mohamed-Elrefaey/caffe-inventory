import 'package:flutter/material.dart';

import '../../core/neo_theme.dart';
import '../../core/app_colors.dart';

/// هيكل الشاشة الموحّد — يستبدل نمط Container → Column → header → divider → Expanded
/// المكرر في كل شاشة.
///
/// مثال:
/// ```dart
/// AppScreenLayout(
///   title: 'المنتجات',
///   neo: neo,
///   countLabel: '٥ منتجات',
///   actions: [AppHeaderButton(label: 'إضافة', icon: Icons.add, onTap: ..., neo: neo)],
///   body: myContent,
/// )
/// ```
class AppScreenLayout extends StatelessWidget {
  final String title;
  final NeoTheme neo;
  final String? countLabel;
  final List<Widget> actions;
  final Widget body;

  /// زر عائم اختياري يظهر في أسفل اليمين فوق المحتوى
  final Widget? floatingActionButton;

  const AppScreenLayout({
    super.key,
    required this.title,
    required this.neo,
    required this.body,
    this.countLabel,
    this.actions = const [],
    this.floatingActionButton,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      color: neo.bg,
      child: Column(
        children: [
          // ── Header ────────────────────────────────────────────────────────
          Container(
            color: neo.bg,
            padding: const EdgeInsets.fromLTRB(20, 16, 20, 12),
            child: Row(
              children: [
                Text(
                  title,
                  style: TextStyle(
                    fontSize: 18,
                    fontWeight: FontWeight.bold,
                    color: neo.text,
                  ),
                ),
                const Spacer(),
                if (countLabel != null) ...[
                  _CountBadge(label: countLabel!, neo: neo),
                  const SizedBox(width: 12),
                ],
                ...actions,
              ],
            ),
          ),
          Container(height: 1, color: neo.divider),
          // ── Content ────────────────────────────────────────────────────────
          Expanded(
            child: Container(
              color: neo.bg,
              child: floatingActionButton == null
                  ? body
                  : Stack(
                      children: [
                        body,
                        Positioned(
                          bottom: 20,
                          right: 20,
                          child: floatingActionButton!,
                        ),
                      ],
                    ),
            ),
          ),
        ],
      ),
    );
  }
}

/// شارة عدد صغيرة في الـ header (مثل "٥ منتجات")
class _CountBadge extends StatelessWidget {
  final String label;
  final NeoTheme neo;
  const _CountBadge({required this.label, required this.neo});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
      decoration: BoxDecoration(
        color: neo.bg,
        borderRadius: BorderRadius.circular(10),
        boxShadow: neo.insetShadow,
      ),
      child: Text(
        label,
        style: TextStyle(
          fontSize: 13,
          fontWeight: FontWeight.bold,
          color: neo.textSub,
        ),
      ),
    );
  }
}

/// زر الإجراء الرئيسي في الـ header — يستبدل GestureDetector → NeoBox → Row(icon, text)
class AppHeaderButton extends StatelessWidget {
  final String label;
  final IconData icon;
  final VoidCallback onTap;
  final NeoTheme neo;
  final Color color;

  const AppHeaderButton({
    super.key,
    required this.label,
    required this.icon,
    required this.onTap,
    required this.neo,
    this.color = AppColors.coffee,
  });

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
        decoration: BoxDecoration(
          color: neo.bg,
          borderRadius: BorderRadius.circular(12),
          boxShadow: neo.raisedShadow,
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, size: 18, color: color),
            const SizedBox(width: 6),
            Text(
              label,
              style: TextStyle(
                fontSize: 13,
                fontWeight: FontWeight.bold,
                color: color,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
