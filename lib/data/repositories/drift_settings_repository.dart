import 'package:drift/drift.dart';
import 'package:uuid/uuid.dart';

import '../../domain/repositories/settings_repository.dart';
import '../database/app_database.dart';

class DriftSettingsRepository implements SettingsRepository {
  DriftSettingsRepository(
    this._database, {
    DateTime Function()? clock,
    String Function()? idGenerator,
  }) : _clock = clock ?? DateTime.now,
       _idGenerator = idGenerator ?? const Uuid().v4;

  final AppDatabase _database;
  final DateTime Function() _clock;
  final String Function() _idGenerator;

  static const defaults = <String, bool>{
    'online_lookup_enabled': false,
    'source_open_library_enabled': true,
    'source_bnf_enabled': true,
  };

  @override
  Stream<Map<String, bool>> watchSettings() =>
      _database.select(_database.appSettings).watch().map((rows) {
        final values = <String, bool>{...defaults};
        for (final row in rows) {
          values[row.key] = row.value == 'true';
        }
        return Map.unmodifiable(values);
      });

  @override
  Future<void> setBool(String key, bool value) async {
    final stored = value.toString();
    await _database.transaction(() async {
      final existing = await (_database.select(
        _database.appSettings,
      )..where((row) => row.key.equals(key))).getSingleOrNull();
      if (existing?.value == stored) return;
      final now = _clock().toUtc();
      if (existing == null) {
        await _database
            .into(_database.appSettings)
            .insert(
              AppSettingsCompanion.insert(
                id: Value(_idGenerator()),
                createdAt: Value(now),
                updatedAt: Value(now),
                key: key,
                value: stored,
              ),
            );
      } else {
        await (_database.update(
          _database.appSettings,
        )..where((row) => row.id.equals(existing.id))).write(
          AppSettingsCompanion(value: Value(stored), updatedAt: Value(now)),
        );
      }
    });
  }
}
