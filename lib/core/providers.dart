import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../data/database/app_database.dart';
import '../data/repositories/drift_work_repository.dart';
import '../domain/repositories/work_repository.dart';

final appDatabaseProvider = Provider<AppDatabase>((ref) {
  final database = AppDatabase();
  ref.onDispose(database.close);
  return database;
});

final workRepositoryProvider = Provider<WorkRepository>((ref) {
  return DriftWorkRepository(ref.watch(appDatabaseProvider));
});
