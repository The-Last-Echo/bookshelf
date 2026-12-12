import 'package:bookshelf/data/database/app_database.dart';
import 'package:bookshelf/data/repositories/drift_loan_repository.dart';
import 'package:bookshelf/data/repositories/drift_reading_repository.dart';
import 'package:bookshelf/data/repositories/drift_work_repository.dart';
import 'package:bookshelf/domain/models/copy.dart';
import 'package:bookshelf/domain/models/edition.dart';
import 'package:bookshelf/domain/models/library_item.dart';
import 'package:bookshelf/domain/repositories/work_errors.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  late AppDatabase database;
  late DriftWorkRepository repository;
  late DriftLoanRepository loanRepository;
  late DateTime now;

  setUp(() {
    database = AppDatabase.forTesting();
    now = DateTime.utc(2026, 12, 12, 10);
    repository = DriftWorkRepository(database, clock: () => now);
    loanRepository = DriftLoanRepository(database, clock: () => now);
  });

  tearDown(() async {
    await database.close();
  });

  Future<({String workId, String editionId, String copyId})> createEdition({
    String? isbn,
    String? secondEditionIsbn,
    CopyDraft? copy,
    String? publisher,
    int? pageCount,
    String? language,
    String? coverPath,
    String format = 'paper',
  }) async {
    final work = await repository.createWork(
      title: 'Book',
      authors: [],
      genres: [],
      summary: '',
      edition: EditionDraft(
        isbn: isbn,
        publisher: publisher,
        pageCount: pageCount,
        language: language,
        coverPath: coverPath,
        format: format,
      ),
      copy: copy,
    );
    final editions = await (database.select(
      database.editions,
    )..where((row) => row.workId.equals(work.id))).get();
    final edition = editions.first;
    final copies = await (database.select(
      database.copies,
    )..where((row) => row.editionId.equals(edition.id))).get();
    if (secondEditionIsbn != null) {
      await repository.addEdition(
        work.id,
        EditionDraft(isbn: secondEditionIsbn),
      );
    }
    return (
      workId: work.id,
      editionId: edition.id,
      copyId: copies.firstOrNull?.id ?? '',
    );
  }

  test(
    'updates edition fields and updatedAt while preserving hidden fields',
    () async {
      final created = await createEdition(
        publisher: 'Old publisher',
        pageCount: 100,
        language: 'en',
        coverPath: 'cover.jpg',
        format: 'ebook',
      );
      now = now.add(const Duration(minutes: 1));

      final updated = await repository.updateEdition(
        created.editionId,
        isbn: '0-306-40615-2',
        publisher: 'New publisher',
        pageCount: 240,
        language: 'fr',
      );

      expect(updated.isbn, '9780306406157');
      expect(updated.publisher, 'New publisher');
      expect(updated.pageCount, 240);
      expect(updated.language, 'fr');
      expect(updated.coverPath, 'cover.jpg');
      expect(updated.format, 'ebook');
      expect(updated.updatedAt, now);
    },
  );

  test(
    'updates copy acquisition details without changing ownership or loans',
    () async {
      final created = await createEdition(
        copy: const CopyDraft(
          purchaseDate: null,
          purchasePriceCents: 500,
          purchasePlace: 'Old shop',
          condition: 'Used',
        ),
      );
      final loan = await loanRepository.lendCopy(
        created.copyId,
        'Alex',
        DateTime.utc(2026, 12, 1),
      );
      now = now.add(const Duration(minutes: 1));

      final updated = await repository.updateCopy(
        created.copyId,
        CopyDetailsDraft(
          purchaseDate: DateTime(2026, 12, 3, 23, 45),
          purchasePriceCents: 1250,
          purchasePlace: 'New shop',
          condition: 'Excellent',
        ),
      );

      expect(updated.ownership, 'owned');
      expect(updated.purchaseDate, DateTime.utc(2026, 12, 3));
      expect(updated.purchaseDate!.isUtc, isTrue);
      expect(updated.purchasePriceCents, 1250);
      expect(updated.purchasePlace, 'New shop');
      expect(updated.condition, 'Excellent');
      expect(updated.updatedAt, now);
      expect((await database.select(database.loans).getSingle()).id, loan.id);
    },
  );

  test('rejects an ISBN used by another active edition', () async {
    final original = await createEdition(isbn: '9780306406157');
    final duplicate = await createEdition(isbn: '9780306406164');

    await expectLater(
      repository.updateEdition(
        duplicate.editionId,
        isbn: '0-306-40615-2',
        publisher: null,
        pageCount: null,
        language: null,
      ),
      throwsA(isA<EditionIsbnConflictException>()),
    );
    expect(
      (await (database.select(
        database.editions,
      )..where((row) => row.id.equals(duplicate.editionId))).getSingle()).isbn,
      '9780306406164',
    );
    expect(original.workId, isNot(duplicate.workId));
  });

  test(
    'clears blank optional edition and copy fields as on addition',
    () async {
      final created = await createEdition(
        isbn: '9780306406157',
        publisher: 'Publisher',
        pageCount: 100,
        language: 'fr',
        copy: const CopyDraft(
          purchasePriceCents: 1000,
          purchasePlace: 'Shop',
          condition: 'Good',
        ),
      );

      await repository.updateEdition(
        created.editionId,
        isbn: '  ',
        publisher: ' ',
        pageCount: 0,
        language: '',
      );
      await repository.updateCopy(
        created.copyId,
        const CopyDetailsDraft(
          purchaseDate: null,
          purchasePriceCents: null,
          purchasePlace: ' ',
          condition: '',
        ),
      );

      final edition = await (database.select(
        database.editions,
      )..where((row) => row.id.equals(created.editionId))).getSingle();
      final copy = await (database.select(
        database.copies,
      )..where((row) => row.id.equals(created.copyId))).getSingle();
      expect(edition.isbn, isNull);
      expect(edition.publisher, isNull);
      expect(edition.pageCount, isNull);
      expect(edition.language, isNull);
      expect(copy.purchaseDate, isNull);
      expect(copy.purchasePriceCents, isNull);
      expect(copy.purchasePlace, isNull);
      expect(copy.condition, isNull);
    },
  );

  test('soft-deletes a copy without removing its row', () async {
    final created = await createEdition(copy: const CopyDraft());

    await repository.softDeleteCopy(created.copyId);

    final copy = await (database.select(
      database.copies,
    )..where((row) => row.id.equals(created.copyId))).getSingle();
    expect(copy.deletedAt, now);
    expect(copy.updatedAt, now);
  });

  test('refuses to delete a copy with a loan in progress', () async {
    final created = await createEdition(copy: const CopyDraft());
    await loanRepository.lendCopy(
      created.copyId,
      'Alex',
      DateTime.utc(2026, 12, 1),
    );

    await expectLater(
      repository.softDeleteCopy(created.copyId),
      throwsA(isA<CopyHasActiveLoanException>()),
    );
    expect(
      (await database.select(database.copies).getSingle()).deletedAt,
      isNull,
    );
  });

  test('refuses to delete an edition with any copy loan in progress', () async {
    final created = await createEdition(
      copy: const CopyDraft(),
      secondEditionIsbn: '9780306406164',
    );
    await loanRepository.lendCopy(
      created.copyId,
      'Alex',
      DateTime.utc(2026, 12, 1),
    );

    await expectLater(
      repository.softDeleteEdition(created.editionId),
      throwsA(isA<EditionHasActiveLoanException>()),
    );
    expect(
      (await (database.select(
            database.editions,
          )..where((row) => row.id.equals(created.editionId))).getSingle())
          .deletedAt,
      isNull,
    );
  });

  test('refuses to delete the last active edition', () async {
    final created = await createEdition();

    await expectLater(
      repository.softDeleteEdition(created.editionId),
      throwsA(isA<LastEditionCannotBeDeletedException>()),
    );
    expect(
      (await database.select(database.editions).getSingle()).deletedAt,
      isNull,
    );
  });

  test('deletes an edition and restores only copies deleted with it', () async {
    final created = await createEdition(
      isbn: '9780306406157',
      copy: const CopyDraft(),
      secondEditionIsbn: '9780306406164',
    );
    final earlierCopy = await repository.addCopy(
      created.editionId,
      const CopyDraft(),
    );
    now = now.add(const Duration(minutes: 1));
    await repository.softDeleteCopy(earlierCopy.id);
    final priorDeletionTime = (await (database.select(
      database.copies,
    )..where((row) => row.id.equals(earlierCopy.id))).getSingle()).deletedAt;
    final cascadeCopy = await repository.addCopy(
      created.editionId,
      const CopyDraft(),
    );

    final deletedCopyCount = await repository.softDeleteEdition(
      created.editionId,
    );
    final deletedEdition = await (database.select(
      database.editions,
    )..where((row) => row.id.equals(created.editionId))).getSingle();
    final deletedCopies = await (database.select(
      database.copies,
    )..where((row) => row.editionId.equals(created.editionId))).get();
    final cascadeDeletedCopy = deletedCopies.singleWhere(
      (row) => row.id == cascadeCopy.id,
    );
    expect(deletedCopyCount, 2);
    expect(deletedEdition.deletedAt, cascadeDeletedCopy.deletedAt);
    expect(cascadeDeletedCopy.deletedAt, isNot(priorDeletionTime));
    expect(
      deletedCopies.singleWhere((row) => row.id == earlierCopy.id).deletedAt,
      priorDeletionTime,
    );
    await expectLater(
      repository.restoreCopy(cascadeCopy.id),
      throwsA(isA<CopyParentEditionDeletedException>()),
    );

    await repository.restoreEdition(created.editionId);

    final restoredCopies = await (database.select(
      database.copies,
    )..where((row) => row.editionId.equals(created.editionId))).get();
    expect(
      (await (database.select(
            database.editions,
          )..where((row) => row.id.equals(created.editionId))).getSingle())
          .deletedAt,
      isNull,
    );
    expect(
      restoredCopies.singleWhere((row) => row.id == cascadeCopy.id).deletedAt,
      isNull,
    );
    expect(
      restoredCopies.singleWhere((row) => row.id == earlierCopy.id).deletedAt,
      priorDeletionTime,
    );
  });

  test('restores a soft-deleted copy alone', () async {
    final created = await createEdition(copy: const CopyDraft());
    final deletedAt = now;
    await repository.softDeleteCopy(created.copyId);
    now = now.add(const Duration(minutes: 1));

    await repository.restoreCopy(created.copyId);

    final copy = await (database.select(
      database.copies,
    )..where((row) => row.id.equals(created.copyId))).getSingle();
    expect(copy.deletedAt, isNull);
    expect(copy.updatedAt, now);
    expect(deletedAt, isNot(now));
  });

  test('restoring an edition rejects a now-conflicting ISBN', () async {
    final created = await createEdition(
      isbn: '9780306406157',
      secondEditionIsbn: '9780306406164',
    );
    await repository.softDeleteEdition(created.editionId);
    await createEdition(isbn: '9780306406157');

    await expectLater(
      repository.restoreEdition(created.editionId),
      throwsA(isA<EditionIsbnConflictException>()),
    );
    expect(
      (await (database.select(
            database.editions,
          )..where((row) => row.id.equals(created.editionId))).getSingle())
          .deletedAt,
      isNotNull,
    );
  });

  test('returning a loan allows the copy to be deleted', () async {
    final created = await createEdition(copy: const CopyDraft());
    final loan = await loanRepository.lendCopy(
      created.copyId,
      'Alex',
      DateTime.utc(2026, 12, 1),
    );
    await loanRepository.returnLoan(loan.id, DateTime.utc(2026, 12, 12));

    await repository.softDeleteCopy(created.copyId);

    expect(
      (await (database.select(
        database.copies,
      )..where((row) => row.id.equals(created.copyId))).getSingle()).deletedAt,
      now,
    );
  });

  test(
    'edition deletion preserves reading and loan history but removes holdings',
    () async {
      final created = await createEdition(
        pageCount: 240,
        copy: const CopyDraft(),
        secondEditionIsbn: '9780306406164',
      );
      final readingRepository = DriftReadingRepository(
        database,
        clock: () => now,
      );
      final reading = await readingRepository.startReading(
        created.workId,
        DateTime.utc(2026, 12, 1),
      );
      await readingRepository.recordProgress(reading.id, 40);
      final loan = await loanRepository.lendCopy(
        created.copyId,
        'Alex',
        DateTime.utc(2026, 12, 1),
      );
      await loanRepository.returnLoan(loan.id, DateTime.utc(2026, 12, 2));

      await repository.softDeleteEdition(created.editionId);

      final libraryItem = (await repository.watchLibraryItems().first).single;
      final readings = await readingRepository
          .watchReadings(created.workId)
          .first;
      final loans = await loanRepository
          .watchLoansForWork(created.workId)
          .first;
      expect(libraryItem.status, LibraryStatus.enCours);
      expect(libraryItem.possede, isFalse);
      expect(readings.single.reading.id, reading.id);
      expect(readings.single.latestProgress?.currentPage, 40);
      expect(loans.single.id, loan.id);
      expect(loans.single.returnedOn, DateTime.utc(2026, 12, 2));
      expect(await database.select(database.readings).get(), hasLength(1));
      expect(
        await database.select(database.readingProgress).get(),
        hasLength(1),
      );
    },
  );

  test('rolls back edition deletion when deleting its copies fails', () async {
    final created = await createEdition(
      copy: const CopyDraft(),
      secondEditionIsbn: '9780306406164',
    );
    await database.customStatement('''
      CREATE TRIGGER reject_copy_deletion
      BEFORE UPDATE ON copies
      WHEN NEW.deleted_at IS NOT NULL
      BEGIN
        SELECT RAISE(ABORT, 'copy deletion rejected');
      END
    ''');

    await expectLater(
      repository.softDeleteEdition(created.editionId),
      throwsA(isA<Exception>()),
    );

    expect(
      (await (database.select(
            database.editions,
          )..where((row) => row.id.equals(created.editionId))).getSingle())
          .deletedAt,
      isNull,
    );
    expect(
      (await database.select(database.copies).getSingle()).deletedAt,
      isNull,
    );
  });
}
