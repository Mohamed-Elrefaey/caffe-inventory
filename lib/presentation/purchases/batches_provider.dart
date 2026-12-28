import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../core/providers.dart';
import '../../data/database/app_database.dart';

/// Streams ALL batches — screens watch this to auto-refresh when batches change
final batchesProvider = StreamProvider<List<Batche>>((ref) {
  final db = ref.watch(databaseProvider);
  return db.watchAllBatches();
});
