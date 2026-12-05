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
  int get schemaVersion => 2;

  @override
  MigrationStrategy get migration => MigrationStrategy(
    onUpgrade: (m, from, to) async {
      if (from < 2) {
        await customStatement('PRAGMA foreign_keys = OFF');
        await m.alterTable(
          // Recreate this table through Drift while preserving its data.
          // ignore: experimental_member_use
          TableMigration(
            works,
            columnTransformer: {
              works.summary: CustomExpression<String>("NULLIF(summary, '')"),
            },
          ),
        );
        await m.alterTable(
          // Recreate this table through Drift while preserving its data.
          // ignore: experimental_member_use
          TableMigration(
            editions,
            columnTransformer: {
              editions.publisher: CustomExpression<String>(
                "NULLIF(publisher, '')",
              ),
              editions.pageCount: CustomExpression<int>(
                'NULLIF(page_count, 0)',
              ),
              editions.language: CustomExpression<String>(
                "NULLIF(language, '')",
              ),
              editions.coverPath: CustomExpression<String>(
                "NULLIF(cover_path, '')",
              ),
            },
          ),
        );
        await m.alterTable(
          // Recreate this table through Drift while preserving its data.
          // ignore: experimental_member_use
          TableMigration(
            copies,
            columnTransformer: {
              copies.purchasePlace: CustomExpression<String>(
                "NULLIF(purchase_place, '')",
              ),
              copies.condition: CustomExpression<String>(
                "NULLIF(condition, '')",
              ),
            },
          ),
        );
        await customStatement('PRAGMA foreign_keys = ON');
      }
    },
    beforeOpen: (details) async {
      await customStatement('PRAGMA foreign_keys = ON');
    },
  );
}
