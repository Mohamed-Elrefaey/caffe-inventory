import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/neo_theme.dart';
import '../../core/app_colors.dart';
import '../dashboard/dashboard_screen.dart';
import '../products/products_screen.dart';
import '../purchases/purchases_screen.dart';
import '../sales/sales_screen.dart';
import '../customers/customers_screen.dart';
import '../stock/stock_screen.dart';
import '../reports/reports_screen.dart';
import '../settings/settings_screen.dart';

class AppShell extends ConsumerStatefulWidget {
  final VoidCallback? onLogout;
  const AppShell({super.key, this.onLogout});

  @override
  ConsumerState<AppShell> createState() => _AppShellState();
}

class _AppShellState extends ConsumerState<AppShell> {
  int _selectedIndex = 0;

  static const _navItems = [
    (
      icon: Icons.dashboard_outlined,
      activeIcon: Icons.dashboard,
      label: 'لوحة التحكم',
    ),
    (icon: Icons.coffee_outlined, activeIcon: Icons.coffee, label: 'المنتجات'),
    (
      icon: Icons.add_shopping_cart_outlined,
      activeIcon: Icons.add_shopping_cart,
      label: 'أوامر الشراء',
    ),
    (
      icon: Icons.inventory_2_outlined,
      activeIcon: Icons.inventory_2,
      label: 'المخزون',
    ),
    (
      icon: Icons.shopping_bag_outlined,
      activeIcon: Icons.shopping_bag,
      label: 'أوامر البيع',
    ),
    (icon: Icons.people_outlined, activeIcon: Icons.people, label: 'العملاء'),
    (
      icon: Icons.assessment_outlined,
      activeIcon: Icons.assessment,
      label: 'الجرد',
    ),
    (
      icon: Icons.settings_outlined,
      activeIcon: Icons.settings,
      label: 'الإعدادات',
    ),
  ];

  static const _screens = [
    DashboardScreen(),
    ProductsScreen(),
    PurchasesScreen(),
    StockScreen(),
    SalesScreen(),
    CustomersScreen(),
    ReportsScreen(),
    SettingsScreen(),
  ];

  static const _accent = AppColors.coffee;

  @override
  Widget build(BuildContext context) {
    final themeMode = ref.watch(themeModeProvider);
    final isDark = themeMode == ThemeMode.dark;
    final neo = NeoTheme(isDark);

    return Scaffold(
      backgroundColor: neo.bg,
      body: Row(
        children: [
          // ── Sidebar ──────────────────────────────────────────────────────
          Container(
            width: 76,
            color: neo.bg,
            child: Column(
              children: [
                const SizedBox(height: 20),
                // Logo
                Container(
                  width: 48,
                  height: 48,
                  decoration: BoxDecoration(
                    color: _accent,
                    shape: BoxShape.circle,
                    boxShadow: neo.raisedShadow,
                  ),
                  child: const Icon(
                    Icons.coffee,
                    color: Colors.white,
                    size: 26,
                  ),
                ),
                const SizedBox(height: 6),
                Text(
                  'Caffè',
                  style: TextStyle(
                    fontSize: 10,
                    fontWeight: FontWeight.bold,
                    color: neo.textSub,
                  ),
                ),
                const SizedBox(height: 16),
                Container(
                  height: 1,
                  margin: const EdgeInsets.symmetric(horizontal: 12),
                  color: neo.divider,
                ),
                const SizedBox(height: 12),

                // Nav items
                Expanded(
                  child: ListView.builder(
                    padding: EdgeInsets.zero,
                    itemCount: _navItems.length,
                    itemBuilder: (ctx, i) {
                      final item = _navItems[i];
                      final selected = _selectedIndex == i;
                      return GestureDetector(
                        onTap: () => setState(() => _selectedIndex = i),
                        child: Container(
                          margin: const EdgeInsets.symmetric(
                            horizontal: 10,
                            vertical: 4,
                          ),
                          padding: const EdgeInsets.symmetric(vertical: 10),
                          decoration: selected
                              ? BoxDecoration(
                                  color: neo.bg,
                                  borderRadius: BorderRadius.circular(14),
                                  boxShadow: neo.insetShadow,
                                )
                              : null,
                          child: Column(
                            children: [
                              Icon(
                                selected ? item.activeIcon : item.icon,
                                color: selected ? _accent : neo.textSub,
                                size: 22,
                              ),
                              const SizedBox(height: 3),
                              Text(
                                item.label,
                                style: TextStyle(
                                  fontSize: 8.5,
                                  fontWeight: selected
                                      ? FontWeight.bold
                                      : FontWeight.normal,
                                  color: selected ? _accent : neo.textSub,
                                ),
                                textAlign: TextAlign.center,
                                maxLines: 2,
                              ),
                            ],
                          ),
                        ),
                      );
                    },
                  ),
                ),

                // ← Back to public view
                Padding(
                  padding: const EdgeInsets.only(bottom: 8),
                  child: Tooltip(
                    message: 'العودة للعرض العام',
                    child: GestureDetector(
                      onTap: widget.onLogout != null
                          ? () => widget.onLogout!()
                          : null,
                      child: Container(
                        width: 48,
                        height: 48,
                        decoration: BoxDecoration(
                          color: neo.bg,
                          shape: BoxShape.circle,
                          boxShadow: neo.raisedShadow,
                        ),
                        child: Icon(Icons.logout, color: neo.textSub, size: 20),
                      ),
                    ),
                  ),
                ),

                // Dark mode toggle
                Padding(
                  padding: const EdgeInsets.only(bottom: 20),
                  child: GestureDetector(
                    onTap: () {
                      ref.read(themeModeProvider.notifier).state = isDark
                          ? ThemeMode.light
                          : ThemeMode.dark;
                    },
                    child: Container(
                      width: 48,
                      height: 28,
                      decoration: BoxDecoration(
                        color: neo.bg,
                        borderRadius: BorderRadius.circular(14),
                        boxShadow: neo.insetShadow,
                      ),
                      child: AnimatedAlign(
                        duration: const Duration(milliseconds: 250),
                        alignment: isDark
                            ? Alignment.centerLeft
                            : Alignment.centerRight,
                        child: Container(
                          width: 22,
                          height: 22,
                          margin: const EdgeInsets.all(3),
                          decoration: BoxDecoration(
                            color: _accent,
                            shape: BoxShape.circle,
                            boxShadow: neo.smallRaisedShadow,
                          ),
                          child: Icon(
                            isDark ? Icons.dark_mode : Icons.light_mode,
                            size: 13,
                            color: Colors.white,
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),

          // ── Divider ──────────────────────────────────────────────────────
          Container(width: 1, color: neo.divider),

          // ── Main content ─────────────────────────────────────────────────
          Expanded(child: _screens[_selectedIndex]),
        ],
      ),
    );
  }
}
