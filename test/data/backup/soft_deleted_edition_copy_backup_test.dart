import 'package:bookshelf/data/backup/backup_service.dart';
import 'package:bookshelf/data/database/app_database.dart';
import 'package:bookshelf/data/repositories/drift_work_repository.dart';
import 'package:bookshelf/domain/models/copy.dart';
import 'package:bookshelf/domain/models/edition.dart';
import 'package:drift/drift.dart' hide isNull, isNotNull;
import 'package:flutter_test/flutter_test.dart';

void main() {
  test(
    'backup restores a soft-deleted edition and its copy identically',
    () async {
      final database = AppDatabase.forTesting();
      final now = DateTime.utc(2026, 12, 12, 10);
      final repository = DriftWorkRepository(database, clock: () => now);
      final work = await repository.createWork(
        title: 'Book with deleted edition',
        authors: [],
        genres: [],
        summary: '',
        edition: const EditionDraft(isbn: '9780306406157'),
        copy: const CopyDraft(condition: 'Used'),
      );
      final edition = await (database.select(
        database.editions,
      )..where((row) => row.workId.equals(work.id))).getSingle();
      final copy = await (database.select(
        database.copies,
      )..where((row) => row.editionId.equals(edition.id))).getSingle();
      await repository.addEdition(
        work.id,
        const EditionDraft(isbn: '9780306406164'),
      );
      await repository.softDeleteEdition(edition.id);

      final deletedEdition = await (database.select(
        database.editions,
      )..where((row) => row.id.equals(edition.id))).getSingle();
      final deletedCopy = await (database.select(
        database.copies,
      )..where((row) => row.id.equals(copy.id))).getSingle();
      final service = BackupService(database, clock: () => now);
      final json = await service.exportJson(appVersion: '1');
      await (database.update(database.editions)
            ..where((row) => row.id.equals(edition.id)))
          .write(const EditionsCompanion(deletedAt: Value(null)));
      await (database.update(database.copies)
            ..where((row) => row.id.equals(copy.id)))
          .write(const CopiesCompanion(deletedAt: Value(null)));
      await service.restoreReplacingAll(json);

      expect(
        await (database.select(
          database.editions,
        )..where((row) => row.id.equals(edition.id))).getSingle(),
        deletedEdition,
      );
      expect(
        await (database.select(
          database.copies,
        )..where((row) => row.id.equals(copy.id))).getSingle(),
        deletedCopy,
      );
      expect(deletedEdition.deletedAt, isNotNull);
      expect(deletedCopy.deletedAt, deletedEdition.deletedAt);
      await database.close();
    },
  );
}
