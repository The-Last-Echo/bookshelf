import 'package:bookshelf/data/database/app_database.dart';
import 'package:drift/drift.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  late AppDatabase database;

  setUp(() {
    database = AppDatabase.forTesting();
  });

  tearDown(() async {
    await database.close();
  });

  test('inserts a work, edition, copy, reading and progress record', () async {
    final work = await database
        .into(database.works)
        .insertReturning(
          WorksCompanion.insert(
            title: 'Example',
            summary: const Value('A summary'),
          ),
        );
    expect(
      RegExp(
        r'^[0-9a-f]{8}-[0-9a-f]{4}-4[0-9a-f]{3}-[89ab][0-9a-f]{3}-[0-9a-f]{12}$',
      ).hasMatch(work.id),
      isTrue,
    );
    expect(work.createdAt.isUtc, isTrue);
    expect(work.updatedAt.isUtc, isTrue);
    final edition = await database
        .into(database.editions)
        .insertReturning(
          EditionsCompanion.insert(
            workId: work.id,
            publisher: const Value('Publisher'),
            pageCount: const Value(240),
            language: const Value('fr'),
            coverPath: const Value('covers/example.jpg'),
          ),
        );
    final copy = await database
        .into(database.copies)
        .insertReturning(
          CopiesCompanion.insert(
            editionId: edition.id,
            ownership: 'owned',
            purchaseDate: Value(DateTime.utc(2026, 1, 1)),
            purchasePriceCents: const Value(1590),
            purchasePlace: const Value('Bookshop'),
            condition: const Value('new'),
          ),
        );
    final reading = await database
        .into(database.readings)
        .insertReturning(
          ReadingsCompanion.insert(
            workId: work.id,
            copyId: Value(copy.id),
            startedAt: Value(DateTime.utc(2026, 2, 1)),
            status: 'in_progress',
          ),
        );

    await database
        .into(database.readingProgress)
        .insert(
          ReadingProgressCompanion.insert(
            readingId: reading.id,
            recordedAt: DateTime.utc(2026, 2, 2),
            currentPage: 42,
          ),
        );

    expect(
      await database.select(database.readingProgress).getSingle().then((row) {
        return row.currentPage;
      }),
      42,
    );
  });

  test('rejects ratings outside the range 1 through 10', () async {
    final work = await database
        .into(database.works)
        .insertReturning(
          WorksCompanion.insert(
            title: 'Example',
            summary: const Value('A summary'),
          ),
        );

    for (final rating in [0, 11]) {
      await expectLater(
        database
            .into(database.readings)
            .insert(
              ReadingsCompanion.insert(
                workId: work.id,
                startedAt: Value(DateTime.utc(2026, 2, 1)),
                status: 'in_progress',
                ratingHalfStars: Value(rating),
              ),
            ),
        throwsA(anything),
      );
    }
  });

  test('rejects a row with an invalid foreign key', () async {
    await expectLater(
      database
          .into(database.collectionWorks)
          .insert(
            CollectionWorksCompanion.insert(
              collectionId: 'missing-collection',
              workId: 'missing-work',
            ),
          ),
      throwsA(anything),
    );
  });

  test('soft deletion keeps the row and records deleted_at', () async {
    final author = await database
        .into(database.authors)
        .insertReturning(AuthorsCompanion.insert(name: 'Example'));
    final deletedAt = DateTime.utc(2026, 3, 1);

    await (database.update(database.authors)
          ..where((row) => row.id.equals(author.id)))
        .write(AuthorsCompanion(deletedAt: Value(deletedAt)));

    final rows = await database.select(database.authors).get();
    expect(rows, hasLength(1));
    expect(rows.single.deletedAt?.toUtc(), deletedAt);
  });
}
