import 'dart:convert';
import 'dart:io';

import 'package:bookshelf/data/backup/path_safety_backup_store.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  late Directory temporaryDirectory;

  setUp(() async {
    temporaryDirectory = await Directory.systemTemp.createTemp(
      'bookshelf-safety-backups-',
    );
  });

  tearDown(() async {
    await temporaryDirectory.delete(recursive: true);
  });

  test(
    'stores, lists, reads and rotates to the three newest backups',
    () async {
      var now = DateTime.utc(2026, 12, 1);
      final store = PathSafetyBackupStore(
        directory: temporaryDirectory,
        clock: () => now,
      );
      for (var index = 1; index <= 4; index++) {
        await store.saveBackup(_backupJson(index));
        now = now.add(const Duration(days: 1));
      }

      final backups = await store.listBackups();

      expect(backups, hasLength(3));
      expect(backups.map((backup) => backup.workCount), [4, 3, 2]);
      expect(backups.first.createdAt, DateTime.utc(2026, 12, 4));
      expect(await store.readBackup(backups.first.id), _backupJson(4));
      expect(await temporaryDirectory.list().length, 1);
      expect(
        await temporaryDirectory.list().first.then(
          (entity) => (entity as Directory).list().length,
        ),
        3,
      );
    },
  );

  test('returns an empty list when no safety backups exist', () async {
    final store = PathSafetyBackupStore(directory: temporaryDirectory);

    expect(await store.listBackups(), isEmpty);
  });
}

String _backupJson(int count) => jsonEncode({
  'tables': [
    {'name': 'works', 'rows': List.filled(count, <String, Object?>{})},
  ],
});
