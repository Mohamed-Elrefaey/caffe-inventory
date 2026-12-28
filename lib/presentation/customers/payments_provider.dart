import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../core/providers.dart';
import '../../data/database/app_database.dart';

/// Streams ALL payments — screens watch this to auto-refresh when payments change
final paymentsProvider = StreamProvider<List<CustomerPayment>>((ref) {
  final db = ref.watch(databaseProvider);
  return db.watchAllPayments();
});
