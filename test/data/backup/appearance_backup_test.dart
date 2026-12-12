import 'dart:convert';

import 'package:bookshelf/data/backup/backup_service.dart';
import 'package:bookshelf/data/database/app_database.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('exports and restores saved appearance setting', () async {
    final database = AppDatabase.forTesting();
    addTearDown(database.close);
    final service = BackupService(
      database,
      clock: () => DateTime.utc(2026, 12, 12),
    );
    await database
        .into(database.appSettings)
        .insert(AppSettingsCompanion.insert(key: 'appearance', value: 'dark'));

    final backup = await service.exportJson(appVersion: 'test');
    final exportedTables =
        ((jsonDecode(backup) as Map<String, dynamic>)['tables'] as List)
            .cast<Map<String, dynamic>>();
    final exportedSettings = exportedTables.singleWhere(
      (table) => table['name'] == 'app_settings',
    );
    final exportedRows =
        (exportedSettings['rows'] as List).cast<Map<String, dynamic>>();
    expect(exportedRows.single['value'], 'dark');

    await database.delete(database.appSettings).go();
    await service.restoreReplacingAll(backup);

    final restored = await database.select(database.appSettings).getSingle();
    expect(restored.key, 'appearance');
    expect(restored.value, 'dark');
  });
}
