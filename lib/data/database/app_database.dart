import 'package:drift/drift.dart';
import 'package:drift/native.dart';
import 'package:drift_flutter/drift_flutter.dart';
import 'package:uuid/uuid.dart';

part 'app_database.g.dart';
part 'tables/common_table.dart';
part 'tables/authors.dart';
part 'tables/works.dart';
part 'tables/work_authors.dart';
part 'tables/genres.dart';
part 'tables/work_genres.dart';
part 'tables/editions.dart';
part 'tables/copies.dart';
part 'tables/readings.dart';
part 'tables/reading_progress.dart';
part 'tables/loans.dart';
part 'tables/quotes.dart';
part 'tables/notes.dart';
part 'tables/collections.dart';
part 'tables/collection_works.dart';

@DriftDatabase(
  tables: [
    Authors,
    Works,
    WorkAuthors,
    Genres,
    WorkGenres,
    Editions,
    Copies,
    Readings,
    ReadingProgress,
    Loans,
    Quotes,
    Notes,
    Collections,
    CollectionWorks,
  ],
)
class AppDatabase extends _$AppDatabase {
  AppDatabase([QueryExecutor? executor])
    : super(executor ?? driftDatabase(name: 'bookshelf'));

  AppDatabase.forTesting() : super(NativeDatabase.memory());

  @override
  int get schemaVersion => 1;

  @override
  MigrationStrategy get migration => MigrationStrategy(
    beforeOpen: (details) async {
      await customStatement('PRAGMA foreign_keys = ON');
    },
  );
}
