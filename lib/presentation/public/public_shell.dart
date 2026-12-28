/// Public Shell — الواجهة العامة (بدون صلاحيات)
///
/// تعرض أوامر البيع + الشراء + العملاء بوضع القراءة فقط.
/// زر القفل يفتح dialog كلمة المرور → لوحة الإدارة.
library;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/app_colors.dart';
import '../../core/auth_service.dart';
import '../../core/neo_theme.dart';
import '../shell/app_shell.dart';
import 'views/public_purchases_view.dart';
import 'views/public_sales_view.dart';
import 'views/public_customers_view.dart';

class PublicShell extends ConsumerStatefulWidget {
  const PublicShell({super.key});

  @override
  ConsumerState<PublicShell> createState() => _PublicShellState();
}

class _PublicShellState extends ConsumerState<PublicShell> {
  int _selectedIndex = 0;

  static const _navItems = [
    (
      icon: Icons.shopping_bag_outlined,
      activeIcon: Icons.shopping_bag,
      label: 'أوامر البيع',
    ),
    (
      icon: Icons.add_shopping_cart_outlined,
      activeIcon: Icons.add_shopping_cart,
      label: 'أوامر الشراء',
    ),
    (icon: Icons.people_outlined, activeIcon: Icons.people, label: 'العملاء'),
  ];

  static const _screens = [
    PublicSalesView(),
    PublicPurchasesView(),
    PublicCustomersView(),
  ];

  @override
  Widget build(BuildContext context) {
    final themeMode = ref.watch(themeModeProvider);
    final isDark = themeMode == ThemeMode.dark;
    final neo = NeoTheme(isDark);

    return Scaffold(
      backgroundColor: neo.bg,
      body: Row(
        children: [
          // ── Sidebar ────────────────────────────────────────────────────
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
                    color: AppColors.coffee,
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
                const SizedBox(height: 4),
                // "عرض عام" badge
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 6,
                    vertical: 2,
                  ),
                  decoration: BoxDecoration(
                    color: AppColors.info.withAlpha(30),
                    borderRadius: BorderRadius.circular(6),
                  ),
                  child: const Text(
                    'عرض',
                    style: TextStyle(
                      fontSize: 8,
                      color: AppColors.info,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ),
                const SizedBox(height: 12),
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
                                color: selected
                                    ? AppColors.coffee
                                    : neo.textSub,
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
                                  color: selected
                                      ? AppColors.coffee
                                      : neo.textSub,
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

                // Dark mode toggle
                GestureDetector(
                  onTap: () => ref.read(themeModeProvider.notifier).state =
                      isDark ? ThemeMode.light : ThemeMode.dark,
                  child: Container(
                    width: 48,
                    height: 28,
                    margin: const EdgeInsets.only(bottom: 10),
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
                          color: AppColors.coffee,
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

                // 🔒 Admin lock button
                Padding(
                  padding: const EdgeInsets.only(bottom: 20),
                  child: GestureDetector(
                    onTap: () => _showPasswordDialog(context),
                    child: Container(
                      width: 48,
                      height: 48,
                      decoration: BoxDecoration(
                        color: neo.bg,
                        shape: BoxShape.circle,
                        boxShadow: neo.raisedShadow,
                      ),
                      child: Icon(
                        Icons.lock_outline,
                        color: neo.textSub,
                        size: 22,
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),

          // ── Divider ──────────────────────────────────────────────────
          Container(width: 1, color: neo.divider),

          // ── Content ──────────────────────────────────────────────────
          Expanded(child: _screens[_selectedIndex]),
        ],
      ),
    );
  }

  // ── Password dialog ──────────────────────────────────────────────────────

  void _showPasswordDialog(BuildContext context) {
    showDialog<void>(
      context: context,
      builder: (ctx) => _PasswordDialog(
        onLogin: (input, dialogCtx) => _tryLogin(input, dialogCtx),
      ),
    );
  }

  Future<bool> _tryLogin(String input, BuildContext dialogCtx) async {
    final auth = ref.read(authServiceProvider);
    final ok = await auth.verify(input);
    if (ok) {
      // Pop the dialog first, then replace the shell
      if (dialogCtx.mounted) Navigator.of(dialogCtx).pop();
      if (mounted) {
        Navigator.of(context).pushReplacement(
          MaterialPageRoute(builder: (_) => const AdminWrapper()),
        );
      }
    }
    return ok;
  }
}

// ─── Password Dialog (StatefulWidget to own its controller lifecycle) ──────────

class _PasswordDialog extends StatefulWidget {
  final Future<bool> Function(String, BuildContext) onLogin;
  const _PasswordDialog({required this.onLogin});

  @override
  State<_PasswordDialog> createState() => _PasswordDialogState();
}

class _PasswordDialogState extends State<_PasswordDialog> {
  final _ctrl = TextEditingController();
  bool _obscure = true;
  String? _error;
  bool _loading = false;

  @override
  void dispose() {
    _ctrl.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (_loading) return;
    setState(() {
      _loading = true;
      _error = null;
    });
    // Pass our BuildContext so _tryLogin can pop the dialog before navigating
    final ok = await widget.onLogin(_ctrl.text, context);
    if (!mounted) return;
    // If ok==true, _tryLogin already popped us — no need to do anything here
    if (!ok) {
      setState(() {
        _loading = false;
        _error = 'كلمة المرور غير صحيحة';
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      title: const Row(
        children: [
          Icon(Icons.admin_panel_settings, color: AppColors.coffee),
          SizedBox(width: 10),
          Text('لوحة الإدارة', style: TextStyle(fontSize: 16)),
        ],
      ),
      content: SizedBox(
        width: 380,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Text(
              'أدخل كلمة المرور للوصول إلى لوحة الإدارة',
              style: TextStyle(fontSize: 15),
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 20),
            TextField(
              controller: _ctrl,
              obscureText: _obscure,
              autofocus: true,
              textAlign: TextAlign.center,
              style: const TextStyle(fontSize: 26, letterSpacing: 10),
              onSubmitted: (_) => _submit(),
              decoration: InputDecoration(
                hintText: '••••••',
                hintStyle: const TextStyle(letterSpacing: 10),
                errorText: _error,
                errorStyle: const TextStyle(fontSize: 14),
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(14),
                ),
                suffixIcon: IconButton(
                  icon: Icon(
                    _obscure ? Icons.visibility_off : Icons.visibility,
                  ),
                  onPressed: () => setState(() => _obscure = !_obscure),
                ),
              ),
            ),
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: const Text('إلغاء'),
        ),
        ElevatedButton.icon(
          icon: _loading
              ? const SizedBox(
                  width: 16,
                  height: 16,
                  child: CircularProgressIndicator(
                    strokeWidth: 2,
                    color: Colors.white,
                  ),
                )
              : const Icon(Icons.login),
          label: const Text('دخول'),
          style: ElevatedButton.styleFrom(
            backgroundColor: AppColors.coffee,
            foregroundColor: Colors.white,
          ),
          onPressed: _loading ? null : _submit,
        ),
      ],
    );
  }
}

// ─── Admin Wrapper ─────────────────────────────────────────────────────────────
// Wraps AppShell and adds a "back to public view" button + "settings" button.

class AdminWrapper extends ConsumerWidget {
  const AdminWrapper({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return AppShell(
      onLogout: () {
        if (context.mounted) {
          Navigator.of(context).pushReplacement(
            MaterialPageRoute(builder: (_) => const PublicShell()),
          );
        }
      },
    );
  }
}
