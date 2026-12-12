import 'dart:async';

import 'package:bookshelf/data/database/app_database.dart';
import 'package:bookshelf/data/repositories/drift_loan_repository.dart';
import 'package:bookshelf/data/repositories/drift_reading_repository.dart';
import 'package:bookshelf/data/repositories/drift_statistics_repository.dart';
import 'package:bookshelf/data/repositories/drift_work_repository.dart';
import 'package:bookshelf/domain/models/copy.dart';
import 'package:bookshelf/domain/models/edition.dart';
import 'package:bookshelf/domain/models/library_item.dart';
import 'package:bookshelf/domain/models/library_statistics.dart';
import 'package:bookshelf/domain/partial_date.dart';
import 'package:drift/drift.dart' hide isNull;
import 'package:flutter_test/flutter_test.dart';

void main() {
  late AppDatabase database;
  late DriftWorkRepository workRepository;
  late DriftReadingRepository readingRepository;
  late DriftLoanRepository loanRepository;
  late DriftStatisticsRepository statisticsRepository;

  setUp(() {
    database = AppDatabase.forTesting();
    DateTime clock() => DateTime(2026, 6, 20, 12);
    workRepository = DriftWorkRepository(database, clock: clock);
    readingRepository = DriftReadingRepository(database, clock: clock);
    loanRepository = DriftLoanRepository(database, clock: clock);
    statisticsRepository = DriftStatisticsRepository(database);
  });

  tearDown(() async {
    await database.close();
  });

  test('snapshot aggregates active rows and excludes soft-deleted works, editions, copies, readings, genres, links and loans', () async {
    final active = await workRepository.createWork(
      title: 'Lecture active',
      authors: [],
      genres: ['Roman'],
      summary: '',
      edition: const EditionDraft(pageCount: 100),
      copy: const CopyDraft(ownership: 'owned'),
    );
    await readingRepository.markAsRead(
      active.id,
      finishedOn: PartialDate(year: 2025),
      ratingHalfStars: 8,
    );
    final activeEdition = (await database.select(database.editions).get())
        .singleWhere((row) => row.workId == active.id);
    final activeCopy = (await database.select(database.copies).get())
        .singleWhere((row) => row.editionId == activeEdition.id);
    await loanRepository.lendCopy(
      activeCopy.id,
      'Personne',
      DateTime(2026, 6, 1),
      DateTime(2026, 6, 19),
    );
    final additionalCopy = await workRepository.addCopy(
      activeEdition.id,
      const CopyDraft(ownership: 'owned'),
    );
    final deletedLoan = await loanRepository.lendCopy(
      additionalCopy.id,
      'Personne',
      DateTime(2026, 6, 1),
      DateTime(2026, 6, 19),
    );
    await (database.update(database.loans)
          ..where((loan) => loan.id.equals(deletedLoan.id)))
        .write(LoansCompanion(deletedAt: Value(DateTime.utc(2026, 6, 20))));

    final fallbackPagesWork = await workRepository.createWork(
      title: 'Pages de l’unique édition',
      authors: [],
      genres: [],
      summary: '',
      edition: const EditionDraft(pageCount: 60),
    );
    await readingRepository.markAsRead(
      fallbackPagesWork.id,
      finishedOn: PartialDate(year: 2021),
    );

    await workRepository.createWork(
      title: 'Emprunt actif',
      authors: [],
      genres: ['Roman'],
      summary: '',
      edition: const EditionDraft(pageCount: 200),
      copy: CopyDraft(
        ownership: 'borrowed',
        borrowDraft: BorrowDraft(
          personName: 'Autre personne',
          startedOn: DateTime(2026, 6, 10),
          dueOn: DateTime(2026, 6, 20),
        ),
      ),
    );

    final deletedReadingWork = await workRepository.createWork(
      title: 'Lecture supprimée',
      authors: [],
      genres: ['Poésie'],
      summary: '',
      edition: const EditionDraft(pageCount: 250),
    );
    final deletedReading = await readingRepository.markAsRead(
      deletedReadingWork.id,
      finishedOn: PartialDate(year: 2024),
    );
    await readingRepository.deleteReading(deletedReading.id);

    final deletedEditionWork = await workRepository.createWork(
      title: 'Édition supprimée',
      authors: [],
      genres: ['Roman'],
      summary: '',
      edition: const EditionDraft(pageCount: 300),
      copy: const CopyDraft(ownership: 'owned'),
    );
    await readingRepository.markAsRead(
      deletedEditionWork.id,
      finishedOn: PartialDate(year: 2023),
    );
    final deletedEdition = (await database.select(database.editions).get())
        .singleWhere((row) => row.workId == deletedEditionWork.id);
    final deletedAt = DateTime.utc(2026, 6, 20);
    await (database.update(database.copies)
          ..where((copy) => copy.editionId.equals(deletedEdition.id)))
        .write(CopiesCompanion(deletedAt: Value(deletedAt)));
    await (database.update(database.editions)
          ..where((edition) => edition.id.equals(deletedEdition.id)))
        .write(EditionsCompanion(deletedAt: Value(deletedAt)));

    await workRepository.createWork(
      title: 'Genre supprimé',
      authors: [],
      genres: ['Supprimé'],
      summary: '',
    );
    final deletedGenre = (await database.select(database.genres).get())
        .singleWhere((row) => row.name == 'Supprimé');
    await (database.update(database.genres)
          ..where((genre) => genre.id.equals(deletedGenre.id)))
        .write(GenresCompanion(deletedAt: Value(deletedAt)));

    final deletedLinkWork = await workRepository.createWork(
      title: 'Lien supprimé',
      authors: [],
      genres: ['Lien retiré'],
      summary: '',
    );
    await (database.update(database.workGenres)
          ..where((link) => link.workId.equals(deletedLinkWork.id)))
        .write(WorkGenresCompanion(deletedAt: Value(deletedAt)));

    final deletedWork = await workRepository.createWork(
      title: 'Œuvre supprimée',
      authors: [],
      genres: ['Roman'],
      summary: '',
      edition: const EditionDraft(pageCount: 900),
      copy: const CopyDraft(ownership: 'owned'),
    );
    await readingRepository.markAsRead(
      deletedWork.id,
      finishedOn: PartialDate(year: 2022),
    );
    await workRepository.softDeleteWork(deletedWork.id);

    final snapshot = await statisticsRepository.watchStatisticsSnapshot().first;
    final statistics = calculateLibraryStatistics(
      snapshot,
      today: DateTime(2026, 6, 20, 12),
    );
    final statuses = {
      for (final item in statistics.statusCounts) item.status: item.count,
    };

    expect(statistics.totalWorks, 7);
    expect(statuses[LibraryStatus.nonLu], 4);
    expect(statuses[LibraryStatus.lu], 3);
    expect(
      statistics.finishedReadingsByYear
          .map((item) => (item.year, item.count))
          .toList(),
      [(2025, 1), (2023, 1), (2021, 1)],
    );
    expect(statistics.averageRatingOutOfFive, 4);
    expect(statistics.ratedWorkCount, 1);
    expect(statistics.pagesRead, 160);
    expect(statistics.readingsWithoutPageCount, 1);
    expect(
      statistics.mostPresentGenres
          .map((item) => (item.name, item.workCount))
          .toList(),
      [('Roman', 3), ('Poésie', 1)],
    );
    expect(statistics.ongoingLentLoans, 1);
    expect(statistics.ongoingBorrowedLoans, 1);
    expect(statistics.overdueLoans, 1);
  });

  test(
    'watchStatisticsSnapshot emits updates after active data changes',
    () async {
      final iterator = StreamIterator<StatisticsSnapshot>(
        statisticsRepository.watchStatisticsSnapshot(),
      );
      expect(await iterator.moveNext(), isTrue);
      expect(iterator.current.works, isEmpty);

      await workRepository.createWork(
        title: 'Nouvelle œuvre',
        authors: [],
        genres: [],
        summary: '',
      );

      expect(await iterator.moveNext(), isTrue);
      expect(iterator.current.works, hasLength(1));
      await iterator.cancel();
    },
  );
}
