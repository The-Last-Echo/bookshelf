import 'package:bookshelf/core/providers.dart';
import 'package:bookshelf/core/strings.dart';
import 'package:bookshelf/data/database/app_database.dart';
import 'package:bookshelf/data/repositories/drift_reading_repository.dart';
import 'package:bookshelf/data/repositories/drift_work_repository.dart';
import 'package:bookshelf/domain/models/copy.dart';
import 'package:bookshelf/domain/models/edition.dart';
import 'package:bookshelf/domain/models/library_statistics.dart';
import 'package:bookshelf/domain/partial_date.dart';
import 'package:bookshelf/domain/repositories/statistics_repository.dart';
import 'package:bookshelf/main.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  late AppDatabase database;

  setUp(() {
    database = AppDatabase.forTesting();
  });

  tearDown(() async {
    await database.close();
  });

  Future<void> pumpApp(
    WidgetTester tester, {
    StatisticsRepository? statisticsRepository,
  }) async {
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          appDatabaseProvider.overrideWithValue(database),
          if (statisticsRepository != null)
            statisticsRepositoryProvider.overrideWithValue(
              statisticsRepository,
            ),
        ],
        child: const BookshelfApp(),
      ),
    );
    await tester.pumpAndSettle();
  }

  Future<void> openStatistics(WidgetTester tester) async {
    await tester.tap(find.byKey(const ValueKey('library-statistics-button')));
    await tester.pumpAndSettle();
  }

  void statisticsWidgetTest(
    String description,
    Future<void> Function(WidgetTester tester) body,
  ) {
    testWidgets(description, (tester) async {
      try {
        await body(tester);
      } finally {
        await tester.pumpWidget(const SizedBox.shrink());
        await tester.pump(const Duration(seconds: 1));
      }
    });
  }

  test('statistics labels use French plural forms', () {
    expect(Strings.libraryBookCount(1), '1 livre');
    expect(Strings.libraryBookCount(2), '2 livres');
    expect(Strings.statisticsFinishedReadingsValue(2), '2 lectures terminées');
    expect(
      Strings.statisticsPagesValue(42, 1),
      'Au moins 42 pages ; 1 lecture sans nombre de pages.',
    );
    expect(
      Strings.statisticsPagesValue(42, 2),
      'Au moins 42 pages ; 2 lectures sans nombre de pages.',
    );
    expect(Strings.statisticsLoanValue(1), '1 prêt');
    expect(Strings.statisticsLoanValue(2), '2 prêts');
  });

  statisticsWidgetTest('empty library shows a dedicated message without bars', (
    tester,
  ) async {
    await pumpApp(tester);
    await openStatistics(tester);

    expect(find.text(Strings.statisticsEmptyLibrary), findsOneWidget);
    expect(find.byType(LinearProgressIndicator), findsNothing);
  });

  statisticsWidgetTest(
    'statistics action opens screen and displays sections with text values',
    (tester) async {
      final work = await DriftWorkRepository(database).createWork(
        title: 'Livre statistique',
        authors: [],
        genres: ['Roman'],
        summary: '',
        edition: const EditionDraft(pageCount: 50),
        copy: const CopyDraft(ownership: 'owned'),
      );
      await DriftReadingRepository(database).markAsRead(
        work.id,
        finishedOn: PartialDate(year: 2025),
        ratingHalfStars: 9,
      );
      await pumpApp(tester);
      await openStatistics(tester);

      expect(find.text(Strings.statistics), findsOneWidget);
      expect(find.text(Strings.statisticsLibrary), findsNWidgets(2));
      expect(find.text(Strings.libraryBookCount(1)), findsWidgets);
      expect(find.text('2025'), findsOneWidget);
      expect(find.text('1 lecture terminée'), findsOneWidget);
      expect(find.text('4,5 sur 5 · 1 œuvre notée'), findsOneWidget);
      expect(find.text('50 pages'), findsOneWidget);
      await tester.scrollUntilVisible(
        find.text('Roman'),
        200,
        scrollable: find.byType(Scrollable).first,
      );
      await tester.pumpAndSettle();
      expect(find.text('Roman'), findsOneWidget);
      expect(find.byType(LinearProgressIndicator), findsWidgets);

      await tester.scrollUntilVisible(
        find.text(Strings.statisticsLoanSection),
        200,
        scrollable: find.byType(Scrollable).first,
      );
      await tester.pumpAndSettle();
      expect(find.text(Strings.statisticsLentLoans), findsOneWidget);
      expect(find.text(Strings.statisticsBorrowedLoans), findsOneWidget);
      expect(find.text(Strings.statisticsOverdueLoans), findsOneWidget);
      expect(find.text('0 prêts'), findsNWidgets(3));
    },
  );

  statisticsWidgetTest(
    'loading errors show a French message and expandable technical cause',
    (tester) async {
      await pumpApp(
        tester,
        statisticsRepository: _FailedStatisticsRepository(),
      );
      await openStatistics(tester);

      expect(find.text(Strings.statisticsLoadingFailed), findsOneWidget);
      expect(find.text(Strings.backupTechnicalDetails), findsOneWidget);
      expect(find.text('database unavailable'), findsNothing);
      await tester.tap(find.text(Strings.backupTechnicalDetails));
      await tester.pumpAndSettle();
      expect(find.text('Bad state: database unavailable'), findsOneWidget);
    },
  );
}

class _FailedStatisticsRepository implements StatisticsRepository {
  @override
  Stream<StatisticsSnapshot> watchStatisticsSnapshot() =>
      Stream.error(StateError('database unavailable'));
}
