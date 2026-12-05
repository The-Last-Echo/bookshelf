import 'package:drift/drift.dart';
import 'package:uuid/uuid.dart';

import '../../domain/isbn.dart';
import '../../domain/models/author.dart';
import '../../domain/models/copy.dart';
import '../../domain/models/edition.dart';
import '../../domain/models/genre.dart';
import '../../domain/models/work.dart';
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
          await _database
              .into(_database.copies)
              .insert(
                CopiesCompanion.insert(
                  id: Value(_idGenerator()),
                  editionId: editionId,
                  ownership: copy.ownership,
                  purchaseDate: Value(copy.purchaseDate),
                  purchasePriceCents: Value(copy.purchasePriceCents),
                  currency: Value(copy.currency),
                  purchasePlace: Value(_optionalText(copy.purchasePlace)),
                  condition: Value(_optionalText(copy.condition)),
                  createdAt: Value(now),
                  updatedAt: Value(now),
                ),
              );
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
    final rows = await (_database.select(
      _database.editions,
    )..where((edition) => edition.isbn.equals(normalizedIsbn))).get();
    if (rows.isEmpty) {
      return null;
    }
    return _mapEdition(rows.first);
  }

  @override
  Future<Work> updateWork(Work work) async {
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
      for (final authorName in work.authors.map((author) => author.name)) {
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
      for (final genreName in work.genres.map((genre) => genre.name)) {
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
      deletedAt: row.deletedAt,
    );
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

  DateTime _now() => _clock().toUtc();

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
