import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../core/providers.dart';
import '../../data/database/app_database.dart';

final exitOrdersProvider = StreamProvider<List<ExitOrder>>((ref) {
  final db = ref.watch(databaseProvider);
  return db.watchAllExitOrders();
});
