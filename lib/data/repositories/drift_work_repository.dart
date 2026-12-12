import 'package:drift/drift.dart';
import 'package:uuid/uuid.dart';

import '../../domain/isbn.dart';
import '../../domain/models/author.dart';
import '../../domain/models/copy.dart';
import '../../domain/models/collection.dart';
import '../../domain/models/edition.dart';
import '../../domain/models/genre.dart';
import '../../domain/models/library_item.dart';
import '../../domain/models/loan.dart';
import '../../domain/models/loan_rules.dart';
import '../../domain/models/reading.dart';
import '../../domain/models/reading_progress_entry.dart';
import '../../domain/models/reading_with_progress.dart';
import '../../domain/models/work.dart';
import '../../domain/models/work_detail.dart';
import '../../domain/models/work_holdings.dart';
import '../../domain/partial_date.dart';
import '../../domain/repositories/loan_errors.dart';
import '../../domain/repositories/work_errors.dart';
import '../../domain/repositories/work_repository.dart';
import '../database/app_database.dart';

class DriftWorkRepository implements WorkRepository {
  DriftWorkRepository(
    this._database, {
    String Function()? idGenerator,
    DateTime Function()? clock,
  }) : _idGenerator = idGenerator ?? const Uuid().v4,
       _clock = clock ?? DateTime.now;

  final AppDatabase _database;
  final String Function() _idGenerator;
  final DateTime Function() _clock;

  @override
  Future<Work> createWork({
    required String title,
    required List<String> authors,
    required List<String> genres,
    required String? summary,
    EditionDraft? edition,
    CopyDraft? copy,
  }) async {
    final storedTitle = _validatedTitle(title);
    if (copy != null && edition == null) {
      throw ArgumentError('A copy requires an edition.');
    }
    final borrowDates = copy == null ? null : _validateCopyDraft(copy);

    final normalizedIsbn = _normalizeOptionalIsbn(edition?.isbn);
    final storedSummary = _optionalText(summary);
    return _database.transaction(() async {
      final now = _now();
      final workId = _idGenerator();
      await _database
          .into(_database.works)
          .insert(
            WorksCompanion.insert(
              id: Value(workId),
              title: storedTitle,
              summary: Value(storedSummary),
              createdAt: Value(now),
              updatedAt: Value(now),
            ),
          );

      final workAuthors = <Author>[];
      final authorIds = <String>{};
      for (final name in authors) {
        final author = await _findOrCreateAuthor(name, now);
        if (!authorIds.add(author.id)) {
          continue;
        }
        workAuthors.add(author);
        await _database
            .into(_database.workAuthors)
            .insert(
              WorkAuthorsCompanion.insert(
                id: Value(_idGenerator()),
                workId: workId,
                authorId: author.id,
                createdAt: Value(now),
                updatedAt: Value(now),
              ),
            );
      }

      final workGenres = <Genre>[];
      final genreIds = <String>{};
      for (final name in genres) {
        final genre = await _findOrCreateGenre(name, now);
        if (!genreIds.add(genre.id)) {
          continue;
        }
        workGenres.add(genre);
        await _database
            .into(_database.workGenres)
            .insert(
              WorkGenresCompanion.insert(
                id: Value(_idGenerator()),
                workId: workId,
                genreId: genre.id,
                createdAt: Value(now),
                updatedAt: Value(now),
              ),
            );
      }

      if (edition != null) {
        final editionId = _idGenerator();
        await _database
            .into(_database.editions)
            .insert(
              EditionsCompanion.insert(
                id: Value(editionId),
                workId: workId,
                isbn: Value(normalizedIsbn),
                publisher: Value(_optionalText(edition.publisher)),
                pageCount: Value(
                  edition.pageCount == 0 ? null : edition.pageCount,
                ),
                language: Value(_optionalText(edition.language)),
                coverPath: Value(_optionalText(edition.coverPath)),
                format: Value(edition.format),
                createdAt: Value(now),
                updatedAt: Value(now),
              ),
            );

        if (copy != null) {
          await _insertCopy(editionId, copy, now, borrowDates: borrowDates);
        }
      }

      return Work(
        id: workId,
        title: storedTitle,
        summary: storedSummary,
        authors: workAuthors,
        genres: workGenres,
        createdAt: now,
        updatedAt: now,
        isFavorite: false,
      );
    });
  }

  @override
  Future<Work?> getWork(String id) async {
    final row =
        await (_database.select(_database.works)
              ..where((work) => work.id.equals(id) & work.deletedAt.isNull()))
            .getSingleOrNull();
    if (row == null) {
      return null;
    }
    return _mapWork(row);
  }

  @override
  Stream<List<Work>> watchWorks() {
    return (_database.select(_database.works)
          ..where((work) => work.deletedAt.isNull()))
        .watch()
        .asyncMap((rows) => Future.wait(rows.map(_mapWork)));
  }

  @override
  Stream<List<LibraryItem>> watchLibraryItems() {
    return _database
        .customSelect(
          'SELECT id FROM works WHERE deleted_at IS NULL',
          readsFrom: {
            _database.works,
            _database.authors,
            _database.workAuthors,
            _database.genres,
            _database.workGenres,
            _database.editions,
            _database.copies,
            _database.readings,
            _database.readingProgress,
            _database.loans,
            _database.collections,
            _database.collectionWorks,
          },
        )
        .watch()
        .asyncMap((_) => _loadLibraryItems());
  }

  Future<List<LibraryItem>> _loadLibraryItems() async {
    final workRows = await (_database.select(
      _database.works,
    )..where((work) => work.deletedAt.isNull())).get();
    final authorRows = await _database.select(_database.authors).get();
    final genreRows = await _database.select(_database.genres).get();
    final authorById = {for (final row in authorRows) row.id: _mapAuthor(row)};
    final genreById = {for (final row in genreRows) row.id: _mapGenre(row)};
    final authorLinks = await (_database.select(
      _database.workAuthors,
    )..where((link) => link.deletedAt.isNull())).get();
    final genreLinks = await (_database.select(
      _database.workGenres,
    )..where((link) => link.deletedAt.isNull())).get();
    final allEditionRows = await _database.select(_database.editions).get();
    final editionRows = allEditionRows
        .where((edition) => edition.deletedAt == null)
        .toList();
    final copyRows = await _database.select(_database.copies).get();
    final loanRows = await (_database.select(
      _database.loans,
    )..where((loan) => loan.deletedAt.isNull())).get();
    final collectionRows = await (_database.select(
      _database.collections,
    )..where((collection) => collection.deletedAt.isNull())).get();
    final collectionById = {
      for (final row in collectionRows)
        row.id: Collection(
          id: row.id,
          name: row.name,
          createdAt: row.createdAt,
          updatedAt: row.updatedAt,
          deletedAt: row.deletedAt,
        ),
    };
    final collectionLinks = await (_database.select(
      _database.collectionWorks,
    )..where((link) => link.deletedAt.isNull())).get();
    final loans = loanRows.map(_mapLoan).toList();
    final readingRows = await (_database.select(
      _database.readings,
    )..where((reading) => reading.deletedAt.isNull())).get();
    final progressRows = await _database.customSelect('''
          SELECT id, reading_id, recorded_at, current_page, created_at,
                 updated_at, deleted_at
          FROM reading_progress
          WHERE deleted_at IS NULL
          ORDER BY recorded_at DESC, rowid DESC
          ''').get();

    final authorIdsByWork = _groupIdsByWork(
      authorLinks.map((link) => (link.workId, link.authorId)),
    );
    final genreIdsByWork = _groupIdsByWork(
      genreLinks.map((link) => (link.workId, link.genreId)),
    );
    final collectionIdsByWork = _groupIdsByWork(
      collectionLinks.map((link) => (link.workId, link.collectionId)),
    );
    final editionsByWork = <String, List<EditionRow>>{};
    final editionById = {
      for (final edition in allEditionRows) edition.id: edition,
    };
    for (final edition in editionRows) {
      editionsByWork.putIfAbsent(edition.workId, () => []).add(edition);
    }
    final copiesById = {for (final copy in copyRows) copy.id: copy};
    final readingsByWork = <String, List<Reading>>{};
    for (final row in readingRows) {
      final reading = Reading(
        id: row.id,
        workId: row.workId,
        copyId: row.copyId,
        startedOn: row.startedAt,
        finishedOn: row.finishedAt == null || row.finishedPrecision == null
            ? null
            : PartialDate.fromStorage(row.finishedAt!, row.finishedPrecision!),
        status: ReadingStatus.fromDatabaseValue(row.status),
        ratingHalfStars: row.ratingHalfStars,
        createdAt: row.createdAt,
        updatedAt: row.updatedAt,
        deletedAt: row.deletedAt,
      );
      readingsByWork.putIfAbsent(row.workId, () => []).add(reading);
    }
    final latestProgressByReading = <String, ReadingProgressEntry>{};
    for (final row in progressRows) {
      latestProgressByReading.putIfAbsent(
        row.read<String>('reading_id'),
        () => ReadingProgressEntry(
          id: row.read<String>('id'),
          readingId: row.read<String>('reading_id'),
          recordedAt: row.read<DateTime>('recorded_at').toUtc(),
          currentPage: row.read<int>('current_page'),
          createdAt: row.read<DateTime>('created_at').toUtc(),
          updatedAt: row.read<DateTime>('updated_at').toUtc(),
          deletedAt: row.read<DateTime?>('deleted_at')?.toUtc(),
        ),
      );
    }

    return workRows.map((row) {
      final authors = (authorIdsByWork[row.id] ?? const <String>[])
          .map((id) => authorById[id])
          .whereType<Author>()
          .toList();
      final genres = (genreIdsByWork[row.id] ?? const <String>[])
          .map((id) => genreById[id])
          .whereType<Genre>()
          .toList();
      final collections =
          (collectionIdsByWork[row.id] ?? const <String>[])
              .map((id) => collectionById[id])
              .whereType<Collection>()
              .toList()
            ..sort(
              (left, right) =>
                  left.name.toLowerCase().compareTo(right.name.toLowerCase()),
            );
      final workEditions = editionsByWork[row.id] ?? const <EditionRow>[];
      final workEditionIds = workEditions.map((edition) => edition.id).toSet();
      final workCopies = copyRows
          .where(
            (copy) =>
                copy.deletedAt == null &&
                workEditionIds.contains(copy.editionId),
          )
          .map(_mapCopy)
          .toList();
      final workCopyIds = workCopies.map((copy) => copy.id).toSet();
      final workLoans = loans
          .where((loan) => workCopyIds.contains(loan.copyId))
          .toList();
      final holdings = calculateWorkHoldings(
        copies: workCopies,
        loans: workLoans,
        today: calendarDate(_clock()),
      );
      final workReadings = readingsByWork[row.id] ?? const <Reading>[];
      final inProgressReading = workReadings.cast<Reading?>().firstWhere(
        (reading) => reading?.status == ReadingStatus.inProgress,
        orElse: () => null,
      );
      final latestProgress = inProgressReading == null
          ? null
          : latestProgressByReading[inProgressReading.id];
      final pageCount = _libraryPageCount(
        inProgressReading,
        workEditions,
        editionById,
        copiesById,
      );
      final work = Work(
        id: row.id,
        title: row.title,
        summary: row.summary,
        authors: authors,
        genres: genres,
        createdAt: row.createdAt,
        updatedAt: row.updatedAt,
        isFavorite: row.isFavorite,
        deletedAt: row.deletedAt,
      );
      return LibraryItem(
        work: work,
        authors: authors,
        genres: genres,
        isbns: [
          for (final edition in workEditions)
            if (edition.isbn != null) edition.isbn!,
        ],
        status: LibraryStatus.fromReadings(workReadings),
        displayedRatingHalfStars: displayedRatingForWork(workReadings),
        currentPage: latestProgress?.currentPage,
        progressPercent: calculateProgressPercent(
          currentPage: latestProgress?.currentPage,
          pageCount: pageCount,
        ),
        lastReadAt: latestFinishedDateForWork(workReadings),
        createdAt: row.createdAt,
        possede: holdings.possede,
        pretee: holdings.pretee,
        empruntee: holdings.empruntee,
        enRetard: holdings.enRetard,
        rendu: holdings.rendu,
        loanPersonNames: holdings.personNames,
        lentPersonNames: holdings.lentPersonNames,
        borrowedPersonNames: holdings.borrowedPersonNames,
        isFavorite: row.isFavorite,
        nextDueOn: holdings.nextDueOn,
        nextLentDueOn: holdings.nextLentDueOn,
        nextBorrowedDueOn: holdings.nextBorrowedDueOn,
        collections: collections,
      );
    }).toList();
  }

  Map<String, List<String>> _groupIdsByWork(
    Iterable<(String, String)> associations,
  ) {
    final result = <String, List<String>>{};
    for (final (workId, itemId) in associations) {
      result.putIfAbsent(workId, () => []).add(itemId);
    }
    return result;
  }

  int? _libraryPageCount(
    Reading? reading,
    List<EditionRow> editions,
    Map<String, EditionRow> editionById,
    Map<String, CopyRow> copiesById,
  ) {
    if (reading?.copyId case final copyId?) {
      final copy = copiesById[copyId];
      final edition = copy == null ? null : editionById[copy.editionId];
      if (edition?.pageCount case final pageCount? when pageCount > 0) {
        return pageCount;
      }
    }
    if (editions.length == 1 && (editions.single.pageCount ?? 0) > 0) {
      return editions.single.pageCount;
    }
    return null;
  }

  @override
  Stream<WorkDetail?> watchWork(String id) {
    return _database
        .customSelect(
          '''
          SELECT
            id,
            updated_at,
            (SELECT COUNT(*) FROM work_authors
              WHERE work_id = works.id AND deleted_at IS NULL) AS author_count,
            (SELECT COUNT(*) FROM work_genres
              WHERE work_id = works.id AND deleted_at IS NULL) AS genre_count,
            (SELECT COUNT(*) FROM editions
              WHERE work_id = works.id AND deleted_at IS NULL) AS edition_count,
            (SELECT COUNT(*) FROM copies
              INNER JOIN editions ON editions.id = copies.edition_id
              WHERE editions.work_id = works.id
                AND editions.deleted_at IS NULL
                AND copies.deleted_at IS NULL) AS copy_count
          FROM works
          WHERE id = ? AND deleted_at IS NULL
          ''',
          variables: [Variable.withString(id)],
          readsFrom: {
            _database.works,
            _database.workAuthors,
            _database.authors,
            _database.workGenres,
            _database.genres,
            _database.editions,
            _database.copies,
          },
        )
        .watch()
        .asyncMap((rows) async {
          if (rows.isEmpty) {
            return null;
          }
          return _mapWorkDetail(rows.single.read<String>('id'));
        });
  }

  @override
  Future<List<Work>> searchWorks(String text) async {
    final query = text.trim().toLowerCase();
    final rows = await (_database.select(
      _database.works,
    )..where((work) => work.deletedAt.isNull())).get();
    final matches = <Work>[];
    for (final row in rows) {
      final work = await _mapWork(row);
      if (work.title.toLowerCase().contains(query) ||
          work.authors.any(
            (author) => author.name.toLowerCase().contains(query),
          )) {
        matches.add(work);
      }
    }
    return matches;
  }

  @override
  Future<Edition?> findEditionByIsbn(String isbn) async {
    final normalizedIsbn = normalizeIsbn(isbn);
    final rows =
        await (_database.select(_database.editions)..where(
              (edition) =>
                  edition.isbn.equals(normalizedIsbn) &
                  edition.deletedAt.isNull(),
            ))
            .get();
    for (final row in rows) {
      final work =
          await (_database.select(_database.works)..where(
                (work) => work.id.equals(row.workId) & work.deletedAt.isNull(),
              ))
              .getSingleOrNull();
      if (work != null) {
        return _mapEdition(row);
      }
    }
    return null;
  }

  @override
  Future<Copy> addCopy(String editionId, CopyDraft copy) async {
    final borrowDates = _validateCopyDraft(copy);
    return _database.transaction(() async {
      final edition =
          await (_database.select(_database.editions)..where(
                (row) => row.id.equals(editionId) & row.deletedAt.isNull(),
              ))
              .getSingleOrNull();
      if (edition == null) {
        throw StateError('Cannot add a copy to missing edition $editionId.');
      }
      final work =
          await (_database.select(_database.works)..where(
                (row) => row.id.equals(edition.workId) & row.deletedAt.isNull(),
              ))
              .getSingleOrNull();
      if (work == null) {
        throw StateError(
          'Cannot add a copy to an edition of missing work ${edition.workId}.',
        );
      }
      final row = await _insertCopy(
        editionId,
        copy,
        _now(),
        borrowDates: borrowDates,
      );
      return _mapCopy(row);
    });
  }

  @override
  Future<Edition> addEdition(
    String workId,
    EditionDraft edition, {
    CopyDraft? copy,
  }) async {
    final borrowDates = copy == null ? null : _validateCopyDraft(copy);
    final normalizedIsbn = _normalizeOptionalIsbn(edition.isbn);
    return _database.transaction(() async {
      final work =
          await (_database.select(
                _database.works,
              )..where((row) => row.id.equals(workId) & row.deletedAt.isNull()))
              .getSingleOrNull();
      if (work == null) {
        throw StateError('Cannot add an edition to missing work $workId.');
      }
      final now = _now();
      final editionRow = await _insertEdition(
        workId,
        edition,
        normalizedIsbn,
        now,
      );
      if (copy != null) {
        await _insertCopy(editionRow.id, copy, now, borrowDates: borrowDates);
      }
      return _mapEdition(editionRow);
    });
  }

  @override
  Future<Edition> updateEdition(
    String editionId, {
    required String? isbn,
    required String? publisher,
    required int? pageCount,
    required String? language,
  }) async {
    final normalizedIsbn = _normalizeOptionalIsbn(isbn);
    final storedPublisher = _optionalText(publisher);
    final storedLanguage = _optionalText(language);
    return _database.transaction(() async {
      final edition =
          await (_database.select(_database.editions)..where(
                (row) => row.id.equals(editionId) & row.deletedAt.isNull(),
              ))
              .getSingleOrNull();
      if (edition == null) {
        throw EditionNotFoundException(editionId);
      }
      final work =
          await (_database.select(_database.works)..where(
                (row) => row.id.equals(edition.workId) & row.deletedAt.isNull(),
              ))
              .getSingleOrNull();
      if (work == null) {
        throw EditionParentWorkDeletedException(edition.workId);
      }
      await _ensureIsbnAvailable(normalizedIsbn, excludingEditionId: editionId);

      final now = _now();
      await (_database.update(
        _database.editions,
      )..where((row) => row.id.equals(editionId))).write(
        EditionsCompanion(
          isbn: Value(normalizedIsbn),
          publisher: Value(storedPublisher),
          pageCount: Value(pageCount == 0 ? null : pageCount),
          language: Value(storedLanguage),
          updatedAt: Value(now),
        ),
      );
      return _mapEdition(
        (await (_database.select(
          _database.editions,
        )..where((row) => row.id.equals(editionId))).getSingle()),
      );
    });
  }

  @override
  Future<Copy> updateCopy(String copyId, CopyDetailsDraft details) async {
    final storedPurchasePlace = _optionalText(details.purchasePlace);
    return _database.transaction(() async {
      final copy =
          await (_database.select(
                _database.copies,
              )..where((row) => row.id.equals(copyId) & row.deletedAt.isNull()))
              .getSingleOrNull();
      if (copy == null) {
        throw WorkCopyNotFoundException(copyId);
      }
      final edition =
          await (_database.select(_database.editions)..where(
                (row) => row.id.equals(copy.editionId) & row.deletedAt.isNull(),
              ))
              .getSingleOrNull();
      if (edition == null) {
        throw CopyParentEditionDeletedException(copy.editionId);
      }
      final work =
          await (_database.select(_database.works)..where(
                (row) => row.id.equals(edition.workId) & row.deletedAt.isNull(),
              ))
              .getSingleOrNull();
      if (work == null) {
        throw EditionParentWorkDeletedException(edition.workId);
      }

      final now = _now();
      await (_database.update(
        _database.copies,
      )..where((row) => row.id.equals(copyId))).write(
        CopiesCompanion(
          purchaseDate: Value(_calendarDate(details.purchaseDate)),
          purchasePriceCents: Value(details.purchasePriceCents),
          purchasePlace: Value(storedPurchasePlace),
          condition: Value(_optionalText(details.condition)),
          updatedAt: Value(now),
        ),
      );
      return _mapCopy(
        (await (_database.select(
          _database.copies,
        )..where((row) => row.id.equals(copyId))).getSingle()),
      );
    });
  }

  @override
  Future<int> softDeleteEdition(String editionId) async {
    return _database.transaction(() async {
      final edition =
          await (_database.select(_database.editions)..where(
                (row) => row.id.equals(editionId) & row.deletedAt.isNull(),
              ))
              .getSingleOrNull();
      if (edition == null) {
        throw EditionNotFoundException(editionId);
      }
      final work =
          await (_database.select(_database.works)..where(
                (row) => row.id.equals(edition.workId) & row.deletedAt.isNull(),
              ))
              .getSingleOrNull();
      if (work == null) {
        throw EditionParentWorkDeletedException(edition.workId);
      }
      final copies = await (_database.select(
        _database.copies,
      )..where((row) => row.editionId.equals(editionId))).get();
      if (await _hasActiveLoanForCopies(copies.map((copy) => copy.id))) {
        throw EditionHasActiveLoanException(editionId);
      }

      final activeEditions =
          await (_database.select(_database.editions)..where(
                (row) =>
                    row.workId.equals(edition.workId) & row.deletedAt.isNull(),
              ))
              .get();
      if (activeEditions.length == 1) {
        throw LastEditionCannotBeDeletedException(edition.workId);
      }

      final now = _now();
      final deletedAt = await _editionDeletionTimestamp(editionId, now);
      await (_database.update(
        _database.editions,
      )..where((row) => row.id.equals(editionId))).write(
        EditionsCompanion(deletedAt: Value(deletedAt), updatedAt: Value(now)),
      );
      final deletedCopies =
          await (_database.update(_database.copies)..where(
                (row) =>
                    row.editionId.equals(editionId) & row.deletedAt.isNull(),
              ))
              .write(
                CopiesCompanion(
                  deletedAt: Value(deletedAt),
                  updatedAt: Value(now),
                ),
              );
      return deletedCopies;
    });
  }

  @override
  Future<void> restoreEdition(String editionId) async {
    await _database.transaction(() async {
      final edition =
          await (_database.select(_database.editions)..where(
                (row) => row.id.equals(editionId) & row.deletedAt.isNotNull(),
              ))
              .getSingleOrNull();
      if (edition == null) {
        throw EditionNotFoundException(editionId);
      }
      final work =
          await (_database.select(_database.works)..where(
                (row) => row.id.equals(edition.workId) & row.deletedAt.isNull(),
              ))
              .getSingleOrNull();
      if (work == null) {
        throw EditionParentWorkDeletedException(edition.workId);
      }
      await _ensureIsbnAvailable(edition.isbn, excludingEditionId: editionId);

      final now = _now();
      final deletedAt = edition.deletedAt!;
      await (_database.update(_database.editions)..where(
            (row) => row.id.equals(editionId) & row.deletedAt.isNotNull(),
          ))
          .write(
            EditionsCompanion(
              deletedAt: const Value(null),
              updatedAt: Value(now),
            ),
          );
      await (_database.update(_database.copies)..where(
            (row) =>
                row.editionId.equals(editionId) &
                row.deletedAt.equals(deletedAt),
          ))
          .write(
            CopiesCompanion(
              deletedAt: const Value(null),
              updatedAt: Value(now),
            ),
          );
    });
  }

  @override
  Future<void> softDeleteCopy(String copyId) async {
    await _database.transaction(() async {
      final copy =
          await (_database.select(
                _database.copies,
              )..where((row) => row.id.equals(copyId) & row.deletedAt.isNull()))
              .getSingleOrNull();
      if (copy == null) {
        throw WorkCopyNotFoundException(copyId);
      }
      if (await _hasActiveLoanForCopies([copyId])) {
        throw CopyHasActiveLoanException(copyId);
      }
      final edition =
          await (_database.select(_database.editions)..where(
                (row) => row.id.equals(copy.editionId) & row.deletedAt.isNull(),
              ))
              .getSingleOrNull();
      if (edition == null) {
        throw CopyParentEditionDeletedException(copy.editionId);
      }
      final now = _now();
      await (_database.update(_database.copies)
            ..where((row) => row.id.equals(copyId)))
          .write(CopiesCompanion(deletedAt: Value(now), updatedAt: Value(now)));
    });
  }

  @override
  Future<void> restoreCopy(String copyId) async {
    await _database.transaction(() async {
      final copy =
          await (_database.select(_database.copies)..where(
                (row) => row.id.equals(copyId) & row.deletedAt.isNotNull(),
              ))
              .getSingleOrNull();
      if (copy == null) {
        throw WorkCopyNotFoundException(copyId);
      }
      final edition =
          await (_database.select(_database.editions)..where(
                (row) => row.id.equals(copy.editionId) & row.deletedAt.isNull(),
              ))
              .getSingleOrNull();
      if (edition == null) {
        throw CopyParentEditionDeletedException(copy.editionId);
      }
      final work =
          await (_database.select(_database.works)..where(
                (row) => row.id.equals(edition.workId) & row.deletedAt.isNull(),
              ))
              .getSingleOrNull();
      if (work == null) {
        throw EditionParentWorkDeletedException(edition.workId);
      }
      final now = _now();
      await (_database.update(_database.copies)
            ..where((row) => row.id.equals(copyId) & row.deletedAt.isNotNull()))
          .write(
            CopiesCompanion(
              deletedAt: const Value(null),
              updatedAt: Value(now),
            ),
          );
    });
  }

  @override
  Future<Work> updateWork(
    Work work, {
    List<String>? authors,
    List<String>? genres,
  }) async {
    final storedTitle = _validatedTitle(work.title);
    final storedSummary = _optionalText(work.summary);
    return _database.transaction(() async {
      final now = _now();
      final existing =
          await (_database.select(_database.works)..where(
                (row) => row.id.equals(work.id) & row.deletedAt.isNull(),
              ))
              .getSingleOrNull();
      if (existing == null) {
        throw StateError('Cannot update missing or deleted work ${work.id}.');
      }

      await (_database.update(
        _database.works,
      )..where((row) => row.id.equals(work.id))).write(
        WorksCompanion(
          title: Value(storedTitle),
          summary: Value(storedSummary),
          updatedAt: Value(now),
        ),
      );

      await (_database.update(
        _database.workAuthors,
      )..where((row) => row.workId.equals(work.id))).write(
        WorkAuthorsCompanion(deletedAt: Value(now), updatedAt: Value(now)),
      );
      await (_database.update(
        _database.workGenres,
      )..where((row) => row.workId.equals(work.id))).write(
        WorkGenresCompanion(deletedAt: Value(now), updatedAt: Value(now)),
      );

      final updatedAuthors = <Author>[];
      final authorIds = <String>{};
      for (final authorName
          in authors ?? work.authors.map((author) => author.name)) {
        final author = await _findOrCreateAuthor(authorName, now);
        if (!authorIds.add(author.id)) {
          continue;
        }
        updatedAuthors.add(author);
        await _database
            .into(_database.workAuthors)
            .insert(
              WorkAuthorsCompanion.insert(
                id: Value(_idGenerator()),
                workId: work.id,
                authorId: author.id,
                createdAt: Value(now),
                updatedAt: Value(now),
              ),
            );
      }

      final updatedGenres = <Genre>[];
      final genreIds = <String>{};
      for (final genreName
          in genres ?? work.genres.map((genre) => genre.name)) {
        final genre = await _findOrCreateGenre(genreName, now);
        if (!genreIds.add(genre.id)) {
          continue;
        }
        updatedGenres.add(genre);
        await _database
            .into(_database.workGenres)
            .insert(
              WorkGenresCompanion.insert(
                id: Value(_idGenerator()),
                workId: work.id,
                genreId: genre.id,
                createdAt: Value(now),
                updatedAt: Value(now),
              ),
            );
      }

      return Work(
        id: work.id,
        title: storedTitle,
        summary: storedSummary,
        authors: updatedAuthors,
        genres: updatedGenres,
        createdAt: existing.createdAt,
        updatedAt: now,
        isFavorite: existing.isFavorite,
      );
    });
  }

  @override
  Future<void> setFavorite(String workId, bool isFavorite) async {
    await _database.transaction(() async {
      final work =
          await (_database.select(
                _database.works,
              )..where((row) => row.id.equals(workId) & row.deletedAt.isNull()))
              .getSingleOrNull();
      if (work == null) {
        throw WorkNotFoundException(workId);
      }
      if (work.isFavorite == isFavorite) {
        return;
      }
      await (_database.update(
        _database.works,
      )..where((row) => row.id.equals(workId) & row.deletedAt.isNull())).write(
        WorksCompanion(isFavorite: Value(isFavorite), updatedAt: Value(_now())),
      );
    });
  }

  @override
  Future<void> softDeleteWork(String id) async {
    final now = _now();
    final updatedRows =
        await (_database.update(
          _database.works,
        )..where((work) => work.id.equals(id) & work.deletedAt.isNull())).write(
          WorksCompanion(deletedAt: Value(now), updatedAt: Value(now)),
        );
    if (updatedRows == 0) {
      throw StateError('Cannot delete missing or deleted work $id.');
    }
  }

  @override
  Future<void> restoreWork(String id) async {
    final updatedRows =
        await (_database.update(
              _database.works,
            )..where((work) => work.id.equals(id) & work.deletedAt.isNotNull()))
            .write(
              WorksCompanion(
                deletedAt: const Value(null),
                updatedAt: Value(_now()),
              ),
            );
    if (updatedRows == 0) {
      throw StateError('Cannot restore missing or active work $id.');
    }
  }

  Future<EditionRow> _insertEdition(
    String workId,
    EditionDraft edition,
    String? normalizedIsbn,
    DateTime now,
  ) {
    return _database
        .into(_database.editions)
        .insertReturning(
          EditionsCompanion.insert(
            id: Value(_idGenerator()),
            workId: workId,
            isbn: Value(normalizedIsbn),
            publisher: Value(_optionalText(edition.publisher)),
            pageCount: Value(edition.pageCount == 0 ? null : edition.pageCount),
            language: Value(_optionalText(edition.language)),
            coverPath: Value(_optionalText(edition.coverPath)),
            format: Value(edition.format),
            createdAt: Value(now),
            updatedAt: Value(now),
          ),
        );
  }

  Future<CopyRow> _insertCopy(
    String editionId,
    CopyDraft copy,
    DateTime now, {
    ValidatedLoanDates? borrowDates,
  }) async {
    final row = await _database
        .into(_database.copies)
        .insertReturning(
          CopiesCompanion.insert(
            id: Value(_idGenerator()),
            editionId: editionId,
            ownership: copy.ownership,
            purchaseDate: Value(_calendarDate(copy.purchaseDate)),
            purchasePriceCents: Value(copy.purchasePriceCents),
            currency: Value(copy.currency),
            purchasePlace: Value(_optionalText(copy.purchasePlace)),
            condition: Value(_optionalText(copy.condition)),
            createdAt: Value(now),
            updatedAt: Value(now),
          ),
        );
    if (borrowDates != null) {
      await _database
          .into(_database.loans)
          .insert(
            LoansCompanion.insert(
              id: Value(_idGenerator()),
              copyId: row.id,
              direction: LoanDirection.borrowed.databaseValue,
              personName: borrowDates.personName,
              startDate: borrowDates.startedOn,
              dueDate: Value(borrowDates.dueOn),
              createdAt: Value(now),
              updatedAt: Value(now),
            ),
          );
    }
    return row;
  }

  Future<void> _ensureIsbnAvailable(
    String? isbn, {
    required String excludingEditionId,
  }) async {
    if (isbn == null) {
      return;
    }
    final matchingEditions =
        await (_database.select(_database.editions)..where(
              (row) =>
                  row.isbn.equals(isbn) &
                  row.id.equals(excludingEditionId).not() &
                  row.deletedAt.isNull(),
            ))
            .get();
    for (final edition in matchingEditions) {
      final work =
          await (_database.select(_database.works)..where(
                (row) => row.id.equals(edition.workId) & row.deletedAt.isNull(),
              ))
              .getSingleOrNull();
      if (work != null) {
        throw EditionIsbnConflictException(isbn);
      }
    }
  }

  Future<bool> _hasActiveLoanForCopies(Iterable<String> copyIds) async {
    final ids = copyIds.toList();
    if (ids.isEmpty) {
      return false;
    }
    final activeLoans =
        await (_database.select(_database.loans)..where(
              (loan) =>
                  loan.copyId.isIn(ids) &
                  loan.returnedDate.isNull() &
                  loan.deletedAt.isNull(),
            ))
            .get();
    return activeLoans.isNotEmpty;
  }

  Future<DateTime> _editionDeletionTimestamp(
    String editionId,
    DateTime now,
  ) async {
    final deletedCopyRows =
        await (_database.select(_database.copies)..where(
              (copy) =>
                  copy.editionId.equals(editionId) & copy.deletedAt.isNotNull(),
            ))
            .get();
    final previousDeletionSeconds = deletedCopyRows
        .map((copy) => copy.deletedAt!.millisecondsSinceEpoch ~/ 1000)
        .toSet();
    var candidate = DateTime.utc(
      now.year,
      now.month,
      now.day,
      now.hour,
      now.minute,
      now.second,
    );
    while (previousDeletionSeconds.contains(
      candidate.millisecondsSinceEpoch ~/ 1000,
    )) {
      candidate = candidate.add(const Duration(seconds: 1));
    }
    return candidate;
  }

  ValidatedLoanDates? _validateCopyDraft(CopyDraft copy) {
    if (copy.ownership != 'owned' && copy.ownership != 'borrowed') {
      throw InvalidCopyOwnershipException(copy.ownership);
    }
    if (copy.ownership == 'owned') {
      if (copy.borrowDraft != null) {
        throw const OwnedCopyCannotHaveLoanException();
      }
      return null;
    }
    final borrowDraft = copy.borrowDraft;
    if (borrowDraft == null) {
      throw const BorrowedCopyRequiresLoanException();
    }
    return validateLoanDraft(
      personName: borrowDraft.personName,
      startedOn: borrowDraft.startedOn,
      dueOn: borrowDraft.dueOn,
      today: calendarDate(_clock()),
    );
  }

  Future<Author> _findOrCreateAuthor(String name, DateTime now) async {
    final storedName = name.trim();
    if (storedName.isEmpty) {
      throw ArgumentError.value(name, 'authors', 'Names must not be empty.');
    }
    final rows = await _database.select(_database.authors).get();
    for (final row in rows) {
      if (row.name.trim().toLowerCase() == storedName.toLowerCase()) {
        return _mapAuthor(row);
      }
    }

    final author = await _database
        .into(_database.authors)
        .insertReturning(
          AuthorsCompanion.insert(
            id: Value(_idGenerator()),
            name: storedName,
            createdAt: Value(now),
            updatedAt: Value(now),
          ),
        );
    return _mapAuthor(author);
  }

  Future<Genre> _findOrCreateGenre(String name, DateTime now) async {
    final storedName = name.trim();
    if (storedName.isEmpty) {
      throw ArgumentError.value(name, 'genres', 'Names must not be empty.');
    }
    final rows = await _database.select(_database.genres).get();
    for (final row in rows) {
      if (row.name.trim().toLowerCase() == storedName.toLowerCase()) {
        return _mapGenre(row);
      }
    }

    final genre = await _database
        .into(_database.genres)
        .insertReturning(
          GenresCompanion.insert(
            id: Value(_idGenerator()),
            name: storedName,
            createdAt: Value(now),
            updatedAt: Value(now),
          ),
        );
    return _mapGenre(genre);
  }

  Future<Work> _mapWork(WorkRow row) async {
    final authorLinks =
        await (_database.select(_database.workAuthors)..where(
              (link) => link.workId.equals(row.id) & link.deletedAt.isNull(),
            ))
            .get();
    final genreLinks =
        await (_database.select(_database.workGenres)..where(
              (link) => link.workId.equals(row.id) & link.deletedAt.isNull(),
            ))
            .get();
    final authors = <Author>[];
    for (final link in authorLinks) {
      final author = await (_database.select(
        _database.authors,
      )..where((item) => item.id.equals(link.authorId))).getSingleOrNull();
      if (author != null) {
        authors.add(_mapAuthor(author));
      }
    }
    final genres = <Genre>[];
    for (final link in genreLinks) {
      final genre = await (_database.select(
        _database.genres,
      )..where((item) => item.id.equals(link.genreId))).getSingleOrNull();
      if (genre != null) {
        genres.add(_mapGenre(genre));
      }
    }
    return Work(
      id: row.id,
      title: row.title,
      summary: row.summary,
      authors: authors,
      genres: genres,
      createdAt: row.createdAt,
      updatedAt: row.updatedAt,
      isFavorite: row.isFavorite,
      deletedAt: row.deletedAt,
    );
  }

  Future<WorkDetail> _mapWorkDetail(String id) async {
    final workRow = await (_database.select(
      _database.works,
    )..where((row) => row.id.equals(id))).getSingle();
    final work = await _mapWork(workRow);
    final editionRows = await (_database.select(
      _database.editions,
    )..where((row) => row.workId.equals(id) & row.deletedAt.isNull())).get();
    final editions = <EditionDetail>[];
    for (final editionRow in editionRows) {
      final copyRows =
          await (_database.select(_database.copies)..where(
                (row) =>
                    row.editionId.equals(editionRow.id) &
                    row.deletedAt.isNull(),
              ))
              .get();
      editions.add(
        EditionDetail(
          edition: _mapEdition(editionRow),
          copies: copyRows.map(_mapCopy).toList(),
        ),
      );
    }
    return WorkDetail(work: work, editions: editions);
  }

  Author _mapAuthor(AuthorRow row) => Author(
    id: row.id,
    name: row.name,
    createdAt: row.createdAt,
    updatedAt: row.updatedAt,
    deletedAt: row.deletedAt,
  );

  Genre _mapGenre(GenreRow row) => Genre(
    id: row.id,
    name: row.name,
    createdAt: row.createdAt,
    updatedAt: row.updatedAt,
    deletedAt: row.deletedAt,
  );

  Edition _mapEdition(EditionRow row) => Edition(
    id: row.id,
    workId: row.workId,
    isbn: row.isbn,
    publisher: row.publisher,
    pageCount: row.pageCount,
    language: row.language,
    coverPath: row.coverPath,
    format: row.format,
    createdAt: row.createdAt,
    updatedAt: row.updatedAt,
    deletedAt: row.deletedAt,
  );

  Copy _mapCopy(CopyRow row) => Copy(
    id: row.id,
    editionId: row.editionId,
    ownership: row.ownership,
    purchaseDate: row.purchaseDate,
    purchasePriceCents: row.purchasePriceCents,
    currency: row.currency,
    purchasePlace: row.purchasePlace,
    condition: row.condition,
    createdAt: row.createdAt,
    updatedAt: row.updatedAt,
    deletedAt: row.deletedAt,
  );

  Loan _mapLoan(LoanRow row) => Loan(
    id: row.id,
    copyId: row.copyId,
    direction: LoanDirection.fromDatabaseValue(row.direction),
    personName: row.personName,
    startedOn: row.startDate,
    dueOn: row.dueDate,
    returnedOn: row.returnedDate,
    createdAt: row.createdAt,
  );

  DateTime _now() => _clock().toUtc();

  DateTime? _calendarDate(DateTime? value) =>
      value == null ? null : DateTime.utc(value.year, value.month, value.day);

  String _validatedTitle(String title) {
    final storedTitle = title.trim();
    if (storedTitle.isEmpty) {
      throw ArgumentError.value(title, 'title', 'Title must not be empty.');
    }
    return storedTitle;
  }

  String? _normalizeOptionalIsbn(String? isbn) {
    if (isbn == null || isbn.trim().isEmpty) {
      return null;
    }
    return normalizeIsbn(isbn);
  }

  String? _optionalText(String? value) {
    final trimmed = value?.trim();
    return trimmed == null || trimmed.isEmpty ? null : trimmed;
  }
}
