import 'dart:async';

import 'package:bookshelf/data/database/app_database.dart';
import 'package:bookshelf/data/repositories/drift_work_repository.dart';
import 'package:bookshelf/domain/models/copy.dart';
import 'package:bookshelf/domain/models/edition.dart';
import 'package:bookshelf/domain/models/library_item.dart';
import 'package:bookshelf/domain/models/work.dart';
import 'package:bookshelf/domain/models/work_detail.dart';
import 'package:bookshelf/domain/repositories/work_errors.dart';
import 'package:bookshelf/data/repositories/drift_reading_repository.dart';
import 'package:drift/drift.dart' hide isNull;
import 'package:flutter_test/flutter_test.dart';

void main() {
  late AppDatabase database;
  late DriftWorkRepository repository;

  setUp(() {
    database = AppDatabase.forTesting();
    repository = DriftWorkRepository(database);
  });

  tearDown(() async {
    await database.close();
  });

  test('reuses names regardless of case and surrounding spaces', () async {
    await repository.createWork(
      title: 'First work',
      authors: ['  Alex Example '],
      genres: ['  Fantasy '],
      summary: '',
    );
    await repository.createWork(
      title: 'Second work',
      authors: ['alex example'],
      genres: ['fantasy'],
      summary: '',
    );

    expect(await database.select(database.authors).get(), hasLength(1));
    expect(await database.select(database.genres).get(), hasLength(1));
  });

  test('stores blank optional fields as null', () async {
    final work = await repository.createWork(
      title: 'Title only',
      authors: [],
      genres: [],
      summary: '  ',
      edition: const EditionDraft(
        publisher: '  ',
        pageCount: 0,
        language: '',
        coverPath: ' ',
      ),
      copy: const CopyDraft(
        ownership: 'owned',
        purchasePlace: ' ',
        condition: '',
      ),
    );

    final storedWork = await database.select(database.works).getSingle();
    final edition = await database.select(database.editions).getSingle();
    final copy = await database.select(database.copies).getSingle();
    expect(work.summary, isNull);
    expect(storedWork.summary, isNull);
    expect(edition.publisher, isNull);
    expect(edition.pageCount, isNull);
    expect(edition.language, isNull);
    expect(edition.coverPath, isNull);
    expect(copy.purchaseDate, isNull);
    expect(copy.purchasePriceCents, isNull);
    expect(copy.purchasePlace, isNull);
    expect(copy.condition, isNull);
  });

  test('normalizes a late local purchase date to its calendar date', () async {
    await repository.createWork(
      title: 'Late purchase',
      authors: [],
      genres: [],
      summary: '',
      edition: const EditionDraft(),
      copy: CopyDraft(
        ownership: 'owned',
        purchaseDate: DateTime(2026, 6, 18, 23, 30),
      ),
    );

    final copy = await database.select(database.copies).getSingle();
    expect(copy.purchaseDate, DateTime.utc(2026, 6, 18));
    expect(copy.purchaseDate!.isUtc, isTrue);
  });

  test('rolls back all rows when edition ID generation fails', () async {
    var generatedIds = 0;
    final failingRepository = DriftWorkRepository(
      database,
      idGenerator: () {
        generatedIds++;
        if (generatedIds == 6) {
          throw StateError('Edition ID generation failed.');
        }
        return 'id-$generatedIds';
      },
    );

    await expectLater(
      failingRepository.createWork(
        title: 'Atomic work',
        authors: ['Author'],
        genres: ['Genre'],
        summary: '',
        edition: const EditionDraft(
          publisher: 'Publisher',
          pageCount: 100,
          language: 'en',
          coverPath: '',
        ),
      ),
      throwsA(isA<StateError>()),
    );

    expect(await database.select(database.works).get(), isEmpty);
    expect(await database.select(database.authors).get(), isEmpty);
    expect(await database.select(database.genres).get(), isEmpty);
  });

  test('watchWorks excludes soft-deleted works', () async {
    final iterator = StreamIterator<List<Work>>(repository.watchWorks());
    expect(await iterator.moveNext(), isTrue);
    expect(iterator.current, isEmpty);

    final work = await repository.createWork(
      title: 'Visible work',
      authors: [],
      genres: [],
      summary: '',
    );
    expect(await iterator.moveNext(), isTrue);
    expect(iterator.current.map((item) => item.id), [work.id]);

    await repository.softDeleteWork(work.id);
    expect(await iterator.moveNext(), isTrue);
    expect(iterator.current, isEmpty);
    await iterator.cancel();
  });

  test(
    'watchLibraryItems reflects reading status, progress, and rating changes',
    () async {
      final work = await repository.createWork(
        title: 'Observed reading',
        authors: [],
        genres: [],
        summary: '',
        edition: const EditionDraft(pageCount: 200),
      );
      final readingRepository = DriftReadingRepository(
        database,
        clock: () => DateTime.utc(2026, 6, 20, 12),
      );
      final iterator = StreamIterator<List<LibraryItem>>(
        repository.watchLibraryItems(),
      );
      expect(await iterator.moveNext(), isTrue);
      expect(iterator.current.single.status, LibraryStatus.nonLu);

      final reading = await readingRepository.startReading(
        work.id,
        DateTime(2026, 6, 1),
      );
      expect(await iterator.moveNext(), isTrue);
      expect(iterator.current.single.status, LibraryStatus.enCours);

      await readingRepository.recordProgress(reading.id, 50);
      expect(await iterator.moveNext(), isTrue);
      expect(iterator.current.single.currentPage, 50);
      expect(iterator.current.single.progressPercent, 25);

      await readingRepository.finishReading(
        reading.id,
        DateTime(2026, 6, 10),
        ratingHalfStars: 5,
      );
      expect(await iterator.moveNext(), isTrue);
      expect(iterator.current.single.status, LibraryStatus.lu);
      expect(iterator.current.single.displayedRatingHalfStars, 5);
      expect(iterator.current.single.lastReadAt, DateTime.utc(2026, 6, 10));

      await readingRepository.setRating(reading.id, 9);
      expect(await iterator.moveNext(), isTrue);
      expect(iterator.current.single.displayedRatingHalfStars, 9);

      final marked = await repository.createWork(
        title: 'Already read',
        authors: [],
        genres: [],
        summary: '',
      );
      await readingRepository.markAsRead(marked.id, ratingHalfStars: 7);
      expect(await iterator.moveNext(), isTrue);
      final markedItem = iterator.current.singleWhere(
        (item) => item.work.id == marked.id,
      );
      expect(markedItem.status, LibraryStatus.lu);
      expect(markedItem.displayedRatingHalfStars, 7);
      await iterator.cancel();
    },
  );

  test(
    'watchLibraryItems excludes deleted works and maps all authors and genres',
    () async {
      final work = await repository.createWork(
        title: 'Several relationships',
        authors: ['Auteur A', 'Auteur B'],
        genres: ['Roman', 'Histoire'],
        summary: '',
      );
      final iterator = StreamIterator<List<LibraryItem>>(
        repository.watchLibraryItems(),
      );
      expect(await iterator.moveNext(), isTrue);
      expect(iterator.current.single.authors.map((author) => author.name), [
        'Auteur A',
        'Auteur B',
      ]);
      expect(iterator.current.single.genres.map((genre) => genre.name), [
        'Roman',
        'Histoire',
      ]);

      await repository.softDeleteWork(work.id);
      expect(await iterator.moveNext(), isTrue);
      expect(iterator.current, isEmpty);
      await iterator.cancel();
    },
  );

  test('addCopy adds a non-deleted copy to an existing edition', () async {
    final work = await repository.createWork(
      title: 'Copies',
      authors: [],
      genres: [],
      summary: '',
      edition: const EditionDraft(isbn: '9780306406157'),
      copy: const CopyDraft(ownership: 'owned'),
    );
    final edition = await database.select(database.editions).getSingle();

    final added = await repository.addCopy(
      edition.id,
      const CopyDraft(
        ownership: 'owned',
        purchasePriceCents: 1250,
        purchasePlace: 'Librairie',
      ),
    );

    expect(added.editionId, edition.id);
    expect(added.purchasePriceCents, 1250);
    expect(
      (await database.select(database.copies).get()).where(
        (copy) => copy.editionId == edition.id,
      ),
      hasLength(2),
    );
    expect((await repository.getWork(work.id))?.id, work.id);
  });

  test('watchWork refreshes its detail when a copy is added', () async {
    final work = await repository.createWork(
      title: 'Observed work',
      authors: [],
      genres: [],
      summary: '',
      edition: const EditionDraft(isbn: '9780306406157'),
      copy: const CopyDraft(ownership: 'owned'),
    );
    final iterator = StreamIterator<WorkDetail?>(repository.watchWork(work.id));
    expect(await iterator.moveNext(), isTrue);
    expect(iterator.current!.editions.single.copies, hasLength(1));
    final editionId = iterator.current!.editions.single.edition.id;

    await repository.addCopy(editionId, const CopyDraft(ownership: 'owned'));

    expect(await iterator.moveNext(), isTrue);
    expect(iterator.current!.editions.single.copies, hasLength(2));
    await iterator.cancel();
  });

  test(
    'addEdition rolls back the edition when adding its copy fails',
    () async {
      final work = await repository.createWork(
        title: 'Atomic edition',
        authors: [],
        genres: [],
        summary: '',
      );
      var generatedIds = 0;
      final failingRepository = DriftWorkRepository(
        database,
        idGenerator: () {
          generatedIds++;
          if (generatedIds == 2) {
            throw StateError('Copy ID generation failed.');
          }
          return 'edition-id-$generatedIds';
        },
      );

      await expectLater(
        failingRepository.addEdition(
          work.id,
          const EditionDraft(isbn: '9780306406157'),
          copy: const CopyDraft(ownership: 'owned'),
        ),
        throwsA(isA<StateError>()),
      );

      expect(await database.select(database.editions).get(), isEmpty);
      expect(await database.select(database.copies).get(), isEmpty);
    },
  );

  test('restoreWork makes a soft-deleted work visible again', () async {
    final work = await repository.createWork(
      title: 'Restorable',
      authors: [],
      genres: [],
      summary: '',
    );
    await repository.softDeleteWork(work.id);
    expect(await repository.getWork(work.id), isNull);

    await repository.restoreWork(work.id);

    expect((await repository.getWork(work.id))?.title, 'Restorable');
  });

  test(
    'updateWork reuses authors and deduplicates their associations',
    () async {
      final firstWork = await repository.createWork(
        title: 'First',
        authors: [],
        genres: [],
        summary: '',
      );
      final secondWork = await repository.createWork(
        title: 'Second',
        authors: ['Shared Author'],
        genres: [],
        summary: '',
      );

      final updated = await repository.updateWork(
        firstWork.copyWith(title: 'First'),
        authors: [' Shared Author ', 'shared author'],
      );

      expect(updated.authors, hasLength(1));
      expect(updated.authors.single.id, secondWork.authors.single.id);
      expect(
        (await (database.select(database.workAuthors)..where(
              (link) =>
                  link.workId.equals(firstWork.id) & link.deletedAt.isNull(),
            ))
            .get()),
        hasLength(1),
      );
    },
  );

  test('searches by title and author', () async {
    final titleMatch = await repository.createWork(
      title: 'A distant shore',
      authors: ['Morgan Example'],
      genres: [],
      summary: '',
    );
    final authorMatch = await repository.createWork(
      title: 'Another story',
      authors: ['Riley Author'],
      genres: [],
      summary: '',
    );

    expect((await repository.searchWorks('DISTANT')).map((work) => work.id), [
      titleMatch.id,
    ]);
    expect(
      (await repository.searchWorks('riley author')).map((work) => work.id),
      [authorMatch.id],
    );
  });

  test('updates updatedAt when a work changes', () async {
    var now = DateTime.utc(2026, 12, 5);
    final clockedRepository = DriftWorkRepository(database, clock: () => now);
    final work = await clockedRepository.createWork(
      title: 'Original title',
      authors: [],
      genres: [],
      summary: '',
    );
    final originalUpdatedAt = work.updatedAt;
    now = now.add(const Duration(seconds: 1));

    await clockedRepository.updateWork(work.copyWith(title: 'Updated title'));

    final storedWork = await (database.select(
      database.works,
    )..where((row) => row.id.equals(work.id))).getSingle();
    expect(storedWork.updatedAt, now);
    expect(storedWork.updatedAt, isNot(originalUpdatedAt));
  });

  test(
    'setFavorite updates favorite and updatedAt only when it changes',
    () async {
      var now = DateTime.utc(2026, 12, 5);
      final clockedRepository = DriftWorkRepository(database, clock: () => now);
      final work = await clockedRepository.createWork(
        title: 'Favorite',
        authors: [],
        genres: [],
        summary: '',
      );
      final createdAt = work.updatedAt;
      now = now.add(const Duration(seconds: 1));

      await clockedRepository.setFavorite(work.id, true);

      final favorited = await database.select(database.works).getSingle();
      expect(favorited.isFavorite, isTrue);
      expect(favorited.updatedAt, now);
      now = now.add(const Duration(seconds: 1));

      await clockedRepository.setFavorite(work.id, true);

      final unchanged = await database.select(database.works).getSingle();
      expect(unchanged.updatedAt, isNot(now));
      expect(unchanged.updatedAt, isNot(createdAt));
      expect(unchanged.updatedAt, favorited.updatedAt);
    },
  );

  test('setFavorite rejects a missing or soft-deleted work', () async {
    final work = await repository.createWork(
      title: 'Deleted favorite',
      authors: [],
      genres: [],
      summary: '',
    );
    await repository.softDeleteWork(work.id);

    await expectLater(
      repository.setFavorite(work.id, true),
      throwsA(isA<WorkNotFoundException>()),
    );
  });

  test(
    'favorite changes refresh library and detail streams and survive restore',
    () async {
      final work = await repository.createWork(
        title: 'Observed favorite',
        authors: [],
        genres: [],
        summary: '',
      );
      final libraryIterator = StreamIterator<List<LibraryItem>>(
        repository.watchLibraryItems(),
      );
      final detailIterator = StreamIterator<WorkDetail?>(
        repository.watchWork(work.id),
      );
      expect(await libraryIterator.moveNext(), isTrue);
      expect(await detailIterator.moveNext(), isTrue);
      expect(libraryIterator.current.single.isFavorite, isFalse);
      expect(detailIterator.current!.work.isFavorite, isFalse);

      await repository.setFavorite(work.id, true);

      expect(await libraryIterator.moveNext(), isTrue);
      expect(await detailIterator.moveNext(), isTrue);
      expect(libraryIterator.current.single.isFavorite, isTrue);
      expect(libraryIterator.current.single.work.isFavorite, isTrue);
      expect(detailIterator.current!.work.isFavorite, isTrue);
      await repository.softDeleteWork(work.id);
      expect(await libraryIterator.moveNext(), isTrue);
      expect(libraryIterator.current, isEmpty);
      expect(await detailIterator.moveNext(), isTrue);
      expect(detailIterator.current, isNull);
      await repository.restoreWork(work.id);
      expect(await libraryIterator.moveNext(), isTrue);
      expect(await detailIterator.moveNext(), isTrue);
      expect(libraryIterator.current.single.isFavorite, isTrue);
      expect(libraryIterator.current.single.work.isFavorite, isTrue);
      expect(detailIterator.current!.work.isFavorite, isTrue);
      await libraryIterator.cancel();
      await detailIterator.cancel();
    },
  );

  test('accepts a blank ISBN for an old edition', () async {
    final work = await repository.createWork(
      title: 'Old book',
      authors: [],
      genres: [],
      summary: '',
      edition: const EditionDraft(
        isbn: '  ',
        publisher: 'Publisher',
        pageCount: 100,
        language: 'en',
        coverPath: '',
      ),
    );

    final edition = await database.select(database.editions).getSingle();
    expect(edition.workId, work.id);
    expect(edition.isbn, isNull);
  });

  test('stores ISBN-10 as ISBN-13 and searches by ISBN-10', () async {
    await repository.createWork(
      title: 'Edition with ISBN',
      authors: [],
      genres: [],
      summary: '',
      edition: const EditionDraft(
        isbn: '0-306-40615-2',
        publisher: 'Publisher',
        pageCount: 100,
        language: 'en',
        coverPath: '',
      ),
    );

    final storedEdition = await database.select(database.editions).getSingle();
    expect(storedEdition.isbn, '9780306406157');
    expect(
      (await repository.findEditionByIsbn('0306406152'))?.id,
      storedEdition.id,
    );
  });
}
