import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../data/database/app_database.dart';

final databaseProvider = Provider<AppDatabase>((ref) {
  final db = AppDatabase();
  ref.onDispose(() => db.close());
  return db;
});

/// ─── Public refresh (الشاشة العامة) ─────────────────────────────────────────
/// Counter that increments whenever any public-facing data changes.
/// All public views watch this so they auto-refresh the moment something is written.
final publicRefreshProvider = StateProvider<int>((ref) => 0);

void triggerPublicRefresh(WidgetRef ref) =>
    ref.read(publicRefreshProvider.notifier).state++;

/// ─── Dashboard stats stream (الداشبورد + التقارير) ──────────────────────────
/// يستمع مباشرة لتغييرات قاعدة البيانات — يتحدث تلقائياً عند أي إضافة/حذف/تعديل
final dashboardStatsProvider = StreamProvider<DashboardStatsData>((ref) {
  final db = ref.watch(databaseProvider);
  return db.watchDashboardStats();
});
