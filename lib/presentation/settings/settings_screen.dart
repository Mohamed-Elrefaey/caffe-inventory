/// شاشة إعدادات لوحة الإدارة — تغيير كلمة المرور + نسخ احتياطي/استعادة
library;

import 'dart:io';

import 'package:file_selector/file_selector.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';

import '../../core/app_colors.dart';
import '../../core/auth_service.dart';
import '../../core/neo_theme.dart';
import '../../core/providers.dart';
import '../shared/widgets.dart';

class SettingsScreen extends ConsumerWidget {
  const SettingsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final neo = NeoTheme(isDark);

    return AppScreenLayout(
      title: 'الإعدادات',
      neo: neo,
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            _Section(
              neo: neo,
              icon: Icons.lock,
              title: 'الأمان',
              children: [
                _ActionTile(
                  neo: neo,
                  icon: Icons.password,
                  title: 'تغيير كلمة مرور الإدارة',
                  subtitle: 'كلمة المرور الافتراضية: 000000',
                  color: AppColors.info,
                  onTap: () => _showChangePasswordDialog(context, ref),
                ),
                _ActionTile(
                  neo: neo,
                  icon: Icons.restore,
                  title: 'إعادة تعيين كلمة المرور',
                  subtitle: 'رجوع إلى 000000',
                  color: AppColors.warning,
                  onTap: () => _confirmResetPassword(context, ref),
                ),
              ],
            ),
            const SizedBox(height: 16),
            _Section(
              neo: neo,
              icon: Icons.backup,
              title: 'النسخ الاحتياطي والاستعادة',
              children: [
                _ActionTile(
                  neo: neo,
                  icon: Icons.save_alt,
                  title: 'نسخ احتياطي للبيانات',
                  subtitle: 'حفظ ملف قاعدة البيانات في مكان تختاره',
                  color: AppColors.success,
                  onTap: () => _backup(context),
                ),
                _ActionTile(
                  neo: neo,
                  icon: Icons.folder_open,
                  title: 'استعادة من نسخة احتياطية',
                  subtitle: 'استبدال البيانات الحالية بملف نسخة سابقة',
                  color: AppColors.danger,
                  onTap: () => _restore(context, ref),
                ),
                _ActionTile(
                  neo: neo,
                  icon: Icons.folder_special,
                  title: 'فتح مجلد البيانات',
                  subtitle: 'الوصول إلى ملفات التطبيق يدوياً',
                  color: AppColors.coffee,
                  onTap: () => _openDataFolder(context),
                ),
              ],
            ),
            const SizedBox(height: 16),
            _Section(
              neo: neo,
              icon: Icons.info_outline,
              title: 'About',
              children: [
                _InfoTile(
                  neo: neo,
                  label: 'Name',
                  value: 'Caffè Pellini — Inventory Management System',
                ),
                _InfoTile(neo: neo, label: 'Version', value: '1.0.0'),
                _InfoTile(
                  neo: neo,
                  label: 'Developer',
                  value: 'Mohamed Elrefaey',
                ),
              ],
            ),
            const SizedBox(height: 16),
            _Section(
              neo: neo,
              icon: Icons.support_agent,
              title: 'Technical Support',
              children: [
                _InfoTile(
                  neo: neo,
                  label: 'Email',
                  value: 'mohamedahmed1422001@gmail.com',
                ),
                _InfoTile(neo: neo, label: 'Phone', value: '01555403974'),
                _InfoTile(neo: neo, label: 'WhatsApp', value: '01100508108'),
              ],
            ),
          ],
        ),
      ),
    );
  }

  // ── Password ──────────────────────────────────────────────────────────────

  void _showChangePasswordDialog(BuildContext context, WidgetRef ref) {
    final currentCtrl = TextEditingController();
    final newCtrl = TextEditingController();
    final confirmCtrl = TextEditingController();
    bool obscure = true;

    showDialog(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setState) => AlertDialog(
          title: const Row(
            children: [
              Icon(Icons.password, color: AppColors.info),
              SizedBox(width: 8),
              Text('تغيير كلمة المرور'),
            ],
          ),
          content: SizedBox(
            width: 380,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                TextField(
                  controller: currentCtrl,
                  obscureText: obscure,
                  decoration: InputDecoration(
                    labelText: 'كلمة المرور الحالية',
                    prefixIcon: const Icon(Icons.lock_outline),
                    suffixIcon: IconButton(
                      icon: Icon(
                        obscure ? Icons.visibility : Icons.visibility_off,
                      ),
                      onPressed: () => setState(() => obscure = !obscure),
                    ),
                  ),
                ),
                const SizedBox(height: 12),
                TextField(
                  controller: newCtrl,
                  obscureText: obscure,
                  decoration: const InputDecoration(
                    labelText: 'كلمة المرور الجديدة',
                    prefixIcon: Icon(Icons.lock),
                  ),
                ),
                const SizedBox(height: 12),
                TextField(
                  controller: confirmCtrl,
                  obscureText: obscure,
                  decoration: const InputDecoration(
                    labelText: 'تأكيد كلمة المرور الجديدة',
                    prefixIcon: Icon(Icons.lock),
                  ),
                ),
              ],
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx),
              child: const Text('إلغاء'),
            ),
            ElevatedButton.icon(
              icon: const Icon(Icons.check),
              label: const Text('حفظ'),
              onPressed: () async {
                final auth = ref.read(authServiceProvider);
                if (!(await auth.verify(currentCtrl.text))) {
                  if (context.mounted) {
                    context.showError('كلمة المرور الحالية غير صحيحة');
                  }
                  return;
                }
                if (newCtrl.text.trim().isEmpty) {
                  if (context.mounted) {
                    context.showError('أدخل كلمة مرور جديدة');
                  }
                  return;
                }
                if (newCtrl.text != confirmCtrl.text) {
                  if (context.mounted) {
                    context.showError('كلمتا المرور غير متطابقتين');
                  }
                  return;
                }
                await auth.changePassword(newCtrl.text);
                if (ctx.mounted) Navigator.pop(ctx);
                if (context.mounted) {
                  context.showSuccess('تم تغيير كلمة المرور ✓');
                }
              },
            ),
          ],
        ),
      ),
    ).then((_) {
      currentCtrl.dispose();
      newCtrl.dispose();
      confirmCtrl.dispose();
    });
  }

  void _confirmResetPassword(BuildContext context, WidgetRef ref) async {
    final ok = await showConfirmDialog(
      context,
      title: 'إعادة تعيين كلمة المرور',
      content: 'سيتم إعادة كلمة المرور إلى 000000. متابعة؟',
      confirmLabel: 'إعادة تعيين',
    );
    if (ok && context.mounted) {
      await ref.read(authServiceProvider).resetToDefault();
      if (context.mounted) context.showSuccess('تم إعادة تعيين كلمة المرور ✓');
    }
  }

  // ── Backup / Restore ──────────────────────────────────────────────────────

  Future<File> _dbFile() async {
    final dir = await getApplicationDocumentsDirectory();
    return File(p.join(dir.path, 'coffee_inventory.db'));
  }

  Future<void> _backup(BuildContext context) async {
    try {
      final dbFile = await _dbFile();
      if (!dbFile.existsSync()) {
        if (context.mounted) context.showError('ملف قاعدة البيانات غير موجود');
        return;
      }
      final ts = DateTime.now();
      final suggested =
          'caffe_pellini_backup_'
          '${ts.year}-${ts.month.toString().padLeft(2, '0')}-${ts.day.toString().padLeft(2, '0')}'
          '_${ts.hour.toString().padLeft(2, '0')}${ts.minute.toString().padLeft(2, '0')}.db';
      final location = await getSaveLocation(
        suggestedName: suggested,
        acceptedTypeGroups: const [
          XTypeGroup(label: 'قاعدة بيانات', extensions: ['db']),
        ],
      );
      if (location == null) return;
      await dbFile.copy(location.path);
      if (context.mounted) {
        context.showSuccess('تم حفظ النسخة الاحتياطية ✓\n${location.path}');
      }
    } catch (e) {
      if (context.mounted) context.showError('فشل النسخ: $e');
    }
  }

  Future<void> _restore(BuildContext context, WidgetRef ref) async {
    try {
      final file = await openFile(
        acceptedTypeGroups: const [
          XTypeGroup(label: 'قاعدة بيانات', extensions: ['db']),
        ],
      );
      if (file == null) return;
      if (!context.mounted) return;
      final ok = await showConfirmDialog(
        context,
        title: 'استعادة النسخة الاحتياطية',
        content:
            'سيتم استبدال جميع البيانات الحالية بمحتوى الملف المختار.\n\n'
            'الملف: ${p.basename(file.path)}\n\n'
            '⚠️ يفضل أخذ نسخة احتياطية أولاً!\n'
            'سيتم إغلاق التطبيق بعد الاستعادة — أعد تشغيله يدوياً.',
        confirmLabel: 'استعادة',
      );
      if (!ok) return;
      final dbFile = await _dbFile();
      await ref.read(databaseProvider).close();
      await File(file.path).copy(dbFile.path);
      if (context.mounted) {
        context.showSuccess('تمت الاستعادة ✓ سيتم الإغلاق الآن');
      }
      await Future.delayed(const Duration(seconds: 2));
      exit(0);
    } catch (e) {
      if (context.mounted) context.showError('فشل الاستعادة: $e');
    }
  }

  Future<void> _openDataFolder(BuildContext context) async {
    try {
      final dir = await getApplicationDocumentsDirectory();
      if (Platform.isWindows) {
        await Process.run('explorer', [dir.path]);
      }
      if (context.mounted) context.showSuccess('تم فتح المجلد');
    } catch (e) {
      if (context.mounted) context.showError('فشل الفتح: $e');
    }
  }
}

// ── Widgets ─────────────────────────────────────────────────────────────────

class _Section extends StatelessWidget {
  final NeoTheme neo;
  final IconData icon;
  final String title;
  final List<Widget> children;
  const _Section({
    required this.neo,
    required this.icon,
    required this.title,
    required this.children,
  });

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.all(16),
    decoration: BoxDecoration(
      color: neo.bg,
      borderRadius: BorderRadius.circular(16),
      boxShadow: neo.raisedShadow,
    ),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            Icon(icon, color: AppColors.coffee, size: 20),
            const SizedBox(width: 8),
            Text(
              title,
              style: TextStyle(
                fontSize: 16,
                fontWeight: FontWeight.bold,
                color: neo.text,
              ),
            ),
          ],
        ),
        Divider(color: neo.divider),
        const SizedBox(height: 4),
        ...children,
      ],
    ),
  );
}

class _ActionTile extends StatelessWidget {
  final NeoTheme neo;
  final IconData icon;
  final String title, subtitle;
  final Color color;
  final VoidCallback onTap;
  const _ActionTile({
    required this.neo,
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.color,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.symmetric(vertical: 4),
    child: InkWell(
      borderRadius: BorderRadius.circular(12),
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.all(12),
        child: Row(
          children: [
            Container(
              width: 42,
              height: 42,
              decoration: BoxDecoration(
                color: color.withAlpha(30),
                borderRadius: BorderRadius.circular(10),
              ),
              child: Icon(icon, color: color, size: 22),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    style: TextStyle(
                      fontSize: 14,
                      fontWeight: FontWeight.bold,
                      color: neo.text,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    subtitle,
                    style: TextStyle(fontSize: 11, color: neo.textSub),
                  ),
                ],
              ),
            ),
            Icon(Icons.chevron_left, color: neo.textSub, size: 20),
          ],
        ),
      ),
    ),
  );
}

class _InfoTile extends StatelessWidget {
  final NeoTheme neo;
  final String label, value;
  const _InfoTile({
    required this.neo,
    required this.label,
    required this.value,
  });

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.symmetric(vertical: 8),
    child: Row(
      children: [
        Text('$label: ', style: TextStyle(fontSize: 13, color: neo.textSub)),
        Expanded(
          child: Text(
            value,
            style: TextStyle(
              fontSize: 13,
              fontWeight: FontWeight.bold,
              color: neo.text,
            ),
          ),
        ),
      ],
    ),
  );
}
