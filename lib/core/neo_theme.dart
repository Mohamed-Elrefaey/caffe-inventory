import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

// ─── Theme Mode Provider ───────────────────────────────────────────────────────
final themeModeProvider = StateProvider<ThemeMode>((ref) => ThemeMode.light);

// ─── Neo Colours ──────────────────────────────────────────────────────────────
class NeoColors {
  // Light
  static const lightBg = Color(0xFFE8EAF0);
  static const lightShadowDark = Color(0xFFC5C8D2);
  static const lightShadowLight = Color(0xFFFFFFFF);
  static const lightText = Color(0xFF2D3250);
  static const lightTextSub = Color(0xFF7C7F8E);
  static const lightDivider = Color(0xFFD0D3DC);

  // Dark
  static const darkBg = Color(0xFF1E2130);
  static const darkShadowDark = Color(0xFF14161F);
  static const darkShadowLight = Color(0xFF282D42);
  static const darkText = Color(0xFFE8EAF0);
  static const darkTextSub = Color(0xFF7C8099);
  static const darkDivider = Color(0xFF2E3348);
}

// ─── NeoTheme helper ──────────────────────────────────────────────────────────
class NeoTheme {
  final bool isDark;
  NeoTheme(this.isDark);

  Color get bg => isDark ? NeoColors.darkBg : NeoColors.lightBg;
  Color get shadowDark =>
      isDark ? NeoColors.darkShadowDark : NeoColors.lightShadowDark;
  Color get shadowLight =>
      isDark ? NeoColors.darkShadowLight : NeoColors.lightShadowLight;
  Color get text => isDark ? NeoColors.darkText : NeoColors.lightText;
  Color get textSub => isDark ? NeoColors.darkTextSub : NeoColors.lightTextSub;
  Color get divider => isDark ? NeoColors.darkDivider : NeoColors.lightDivider;

  List<BoxShadow> get raisedShadow => [
    BoxShadow(color: shadowDark, offset: const Offset(6, 6), blurRadius: 14),
    BoxShadow(color: shadowLight, offset: const Offset(-6, -6), blurRadius: 14),
  ];

  List<BoxShadow> get insetShadow => [
    BoxShadow(color: shadowDark, offset: const Offset(3, 3), blurRadius: 8),
    BoxShadow(color: shadowLight, offset: const Offset(-3, -3), blurRadius: 8),
  ];

  List<BoxShadow> get smallRaisedShadow => [
    BoxShadow(color: shadowDark, offset: const Offset(3, 3), blurRadius: 8),
    BoxShadow(color: shadowLight, offset: const Offset(-3, -3), blurRadius: 8),
  ];

  BoxDecoration raisedBox({double radius = 16}) => BoxDecoration(
    color: bg,
    borderRadius: BorderRadius.circular(radius),
    boxShadow: raisedShadow,
  );

  BoxDecoration insetBox({double radius = 12}) => BoxDecoration(
    color: bg,
    borderRadius: BorderRadius.circular(radius),
    boxShadow: insetShadow,
  );

  BoxDecoration iconBadge(Color accent) => BoxDecoration(
    color: accent.withAlpha(isDark ? 40 : 25),
    shape: BoxShape.circle,
    boxShadow: smallRaisedShadow,
  );
}

// ─── Widgets ──────────────────────────────────────────────────────────────────

class NeoBox extends StatelessWidget {
  final Widget child;
  final double radius;
  final EdgeInsetsGeometry padding;
  final bool inset;
  final NeoTheme neo;

  const NeoBox({
    super.key,
    required this.child,
    required this.neo,
    this.radius = 16,
    this.padding = const EdgeInsets.all(16),
    this.inset = false,
  });

  @override
  Widget build(BuildContext context) => Container(
    padding: padding,
    decoration: inset
        ? neo.insetBox(radius: radius)
        : neo.raisedBox(radius: radius),
    child: child,
  );
}

class NeoIconBadge extends StatelessWidget {
  final IconData icon;
  final Color color;
  final NeoTheme neo;
  final double size;

  const NeoIconBadge({
    super.key,
    required this.icon,
    required this.color,
    required this.neo,
    this.size = 44,
  });

  @override
  Widget build(BuildContext context) => Container(
    width: size,
    height: size,
    decoration: neo.iconBadge(color),
    child: Icon(icon, color: color, size: size * 0.5),
  );
}

class NeoSectionLabel extends StatelessWidget {
  final String text;
  final IconData icon;
  final Color? color;
  final NeoTheme neo;

  const NeoSectionLabel({
    super.key,
    required this.text,
    required this.icon,
    required this.neo,
    this.color,
  });

  @override
  Widget build(BuildContext context) {
    final c = color ?? neo.text;
    return Row(
      children: [
        Icon(icon, size: 16, color: c),
        const SizedBox(width: 8),
        Text(
          text,
          style: TextStyle(
            fontSize: 14,
            fontWeight: FontWeight.bold,
            color: c,
            letterSpacing: 0.3,
          ),
        ),
      ],
    );
  }
}
