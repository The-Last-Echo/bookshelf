import 'package:bookshelf/core/providers.dart';
import 'package:bookshelf/core/strings.dart';
import 'package:bookshelf/data/database/app_database.dart';
import 'package:bookshelf/data/repositories/drift_reading_repository.dart';
import 'package:bookshelf/data/repositories/drift_work_repository.dart';
import 'package:bookshelf/domain/models/copy.dart';
import 'package:bookshelf/domain/models/edition.dart';
import 'package:bookshelf/domain/partial_date.dart';
import 'package:bookshelf/features/reading/half_star_rating_selector.dart';
import 'package:bookshelf/main.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  late AppDatabase database;
  late DateTime now;

  setUp(() {
    database = AppDatabase.forTesting();
    now = DateTime(2026, 12, 6, 10);
  });

  tearDown(() async {
    await database.close();
  });

  Future<void> pumpBook(
    WidgetTester tester, {
    int? pageCount,
    String? ownership,
  }) async {
    final work = await DriftWorkRepository(database).createWork(
      title: 'Livre de lecture',
      authors: [],
      genres: [],
      summary: '',
      edition: ownership == null && pageCount == null
          ? null
          : EditionDraft(pageCount: pageCount),
      copy: ownership == null
          ? null
          : CopyDraft(
              ownership: ownership,
              borrowDraft: ownership == 'borrowed'
                  ? BorrowDraft(
                      personName: 'Lecteur test',
                      startedOn: DateTime(now.year, now.month, now.day),
                    )
                  : null,
            ),
    );
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          appDatabaseProvider.overrideWithValue(database),
          clockProvider.overrideWithValue(() => now),
        ],
        child: const BookshelfApp(),
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text(work.title));
    await tester.pumpAndSettle();
  }

  Future<void> startReading(WidgetTester tester) async {
    await tester.tap(find.byKey(const ValueKey('reading-start')));
    await tester.pumpAndSettle();
    await tester.tap(find.text(Strings.confirm).last);
    await tester.pumpAndSettle();
  }

  Future<void> selectMarkReadPrecision(
    WidgetTester tester,
    String precision,
  ) async {
    await tester.tap(find.byKey(const ValueKey('mark-read-precision')));
    await tester.pumpAndSettle();
    await tester.tap(find.text(precision).last);
    await tester.pumpAndSettle();
  }

  Future<void> confirmMarkAsRead(WidgetTester tester) async {
    await tester.tap(find.text(Strings.confirm).last);
    await tester.pumpAndSettle();
  }

  Future<void> finishReading(
    WidgetTester tester, {
    int? ratingHalfStars,
  }) async {
    await tester.tap(find.byKey(const ValueKey('reading-finish')));
    await tester.pumpAndSettle();
    if (ratingHalfStars != null) {
      final starIndex = (ratingHalfStars - 1) ~/ 2;
      final key = ratingHalfStars.isOdd
          ? 'rating-half-left-$starIndex'
          : 'rating-half-right-$starIndex';
      await tester.tap(find.byKey(ValueKey(key)));
      await tester.pumpAndSettle();
    }
    await tester.tap(find.text(Strings.finishReading).last);
    await tester.pumpAndSettle();
  }

  void readingWidgetTest(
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

  readingWidgetTest('starting a reading changes the section to in progress', (
    tester,
  ) async {
    await pumpBook(tester);
    expect(find.text(Strings.startReading), findsOneWidget);

    await startReading(tester);

    expect(
      find.byKey(const ValueKey('reading-in-progress-status')),
      findsOneWidget,
    );
    expect(find.byKey(const ValueKey('reading-update-page')), findsOneWidget);
  });

  readingWidgetTest('page update displays progress and percentage', (
    tester,
  ) async {
    await pumpBook(tester, pageCount: 100);
    await startReading(tester);
    await tester.tap(find.byKey(const ValueKey('reading-update-page')));
    await tester.pumpAndSettle();
    await tester.enterText(
      find.byKey(const ValueKey('reading-page-input')),
      '25',
    );
    await tester.tap(find.text(Strings.confirm).last);
    await tester.pumpAndSettle();

    expect(find.byType(LinearProgressIndicator), findsOneWidget);
    expect(find.text('Page 25 sur 100 (25 %)'), findsOneWidget);
  });

  readingWidgetTest('page beyond the edition count is rejected clearly', (
    tester,
  ) async {
    await pumpBook(tester, pageCount: 100);
    await startReading(tester);
    await tester.tap(find.byKey(const ValueKey('reading-update-page')));
    await tester.pumpAndSettle();
    await tester.enterText(
      find.byKey(const ValueKey('reading-page-input')),
      '101',
    );
    await tester.tap(find.text(Strings.confirm).last);
    await tester.pumpAndSettle();

    expect(find.text(Strings.pageNumberTooHigh(100)), findsOneWidget);
    expect(find.byKey(const ValueKey('reading-page-input')), findsOneWidget);
  });

  readingWidgetTest('unknown page count shows no bar or percentage', (
    tester,
  ) async {
    await pumpBook(tester, pageCount: null, ownership: 'borrowed');
    await startReading(tester);
    await tester.tap(find.byKey(const ValueKey('reading-update-page')));
    await tester.pumpAndSettle();
    await tester.enterText(
      find.byKey(const ValueKey('reading-page-input')),
      '17',
    );
    await tester.tap(find.text(Strings.confirm).last);
    await tester.pumpAndSettle();

    expect(find.text('Page 17'), findsOneWidget);
    expect(find.byType(LinearProgressIndicator), findsNothing);
    expect(find.textContaining('%'), findsNothing);
  });

  readingWidgetTest('finish accepts a half-star rating and an unrated reread', (
    tester,
  ) async {
    await pumpBook(tester);
    await startReading(tester);
    await finishReading(tester, ratingHalfStars: 9);

    expect(find.text(Strings.ratingLabel(9)), findsWidgets);

    now = DateTime(2026, 12, 7, 10);
    await tester.tap(find.text(Strings.reread));
    await tester.pumpAndSettle();
    await tester.tap(find.text(Strings.confirm).last);
    await tester.pumpAndSettle();
    await finishReading(tester);

    expect(find.text(Strings.ratingLabel(9)), findsWidgets);
    expect(find.text(Strings.readingFinished), findsNWidgets(2));
    expect(find.text(Strings.noRating), findsNothing);
  });

  readingWidgetTest('abandoning and rereading puts the newest reading first', (
    tester,
  ) async {
    await pumpBook(tester);
    await startReading(tester);
    await tester.tap(find.byKey(const ValueKey('reading-abandon')));
    await tester.pumpAndSettle();
    await tester.tap(find.text(Strings.abandonReading).last);
    await tester.pumpAndSettle();

    expect(find.text(Strings.readingAbandoned), findsOneWidget);
    expect(find.text(Strings.reread), findsOneWidget);
    now = DateTime(2026, 12, 7, 10);
    await tester.tap(find.text(Strings.reread));
    await tester.pumpAndSettle();
    await tester.tap(find.text(Strings.confirm).last);
    await tester.pumpAndSettle();

    expect(
      find.byKey(const ValueKey('reading-in-progress-status')),
      findsOneWidget,
    );
    expect(find.text(Strings.readingAbandoned), findsOneWidget);
    expect(find.text(Strings.readingHistory), findsOneWidget);
    final newer = tester.getTopLeft(find.text('Début : 7 décembre 2026'));
    final older = tester.getTopLeft(find.text('Début : 6 décembre 2026'));
    expect(newer.dy, lessThan(older.dy));
  });

  readingWidgetTest('finished reading rating can be changed and removed', (
    tester,
  ) async {
    await pumpBook(tester);
    await startReading(tester);
    await finishReading(tester, ratingHalfStars: 7);
    final readingId = (await database.select(database.readings).getSingle()).id;
    await tester.tap(find.byKey(ValueKey('reading-edit-rating-$readingId')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('rating-half-left-4')));
    await tester.tap(find.text(Strings.saveRating));
    await tester.pumpAndSettle();

    expect(find.text(Strings.ratingLabel(9)), findsWidgets);

    await tester.tap(find.byKey(ValueKey('reading-edit-rating-$readingId')));
    await tester.pumpAndSettle();
    await tester.tap(find.text(Strings.removeRating));
    await tester.tap(find.text(Strings.saveRating));
    await tester.pumpAndSettle();

    expect(find.text(Strings.ratingLabel(9)), findsNothing);
  });

  readingWidgetTest(
    'deleting a reading asks for confirmation before rereading',
    (tester) async {
      await pumpBook(tester);
      await startReading(tester);
      await tester.tap(find.byTooltip(Strings.deleteReading).first);
      await tester.pumpAndSettle();

      expect(find.text(Strings.confirmDeleteReading), findsOneWidget);
      await tester.tap(find.text(Strings.deleteReading).last);
      await tester.pumpAndSettle();

      expect(find.text(Strings.startReading), findsOneWidget);
      await startReading(tester);
      expect(await database.select(database.readings).get(), hasLength(2));
      expect(
        find.byKey(const ValueKey('reading-in-progress-status')),
        findsOneWidget,
      );
    },
  );

  readingWidgetTest('the date picker uses French month names', (tester) async {
    await pumpBook(tester);
    await tester.tap(find.byKey(const ValueKey('reading-start')));
    await tester.pumpAndSettle();
    await tester.tap(find.text(Strings.startDate));
    await tester.pumpAndSettle();

    expect(find.text('décembre 2026'), findsOneWidget);
  });

  readingWidgetTest('marks a book as read with an unknown date and rereads', (
    tester,
  ) async {
    await pumpBook(tester);
    await tester.tap(find.byKey(const ValueKey('reading-mark-as-read')));
    await tester.pumpAndSettle();
    expect(find.text(Strings.unknownPrecision), findsOneWidget);
    await confirmMarkAsRead(tester);

    final reading = await database.select(database.readings).getSingle();
    expect(reading.status, 'finished');
    expect(reading.startedAt, isNull);
    expect(reading.finishedAt, isNull);
    expect(reading.finishedPrecision, isNull);
    expect(
      find.text('${Strings.readingFinishedOn} : ${Strings.unknownDate}'),
      findsOneWidget,
    );
    expect(find.text(Strings.reread), findsOneWidget);

    await tester.tap(find.text(Strings.reread));
    await tester.pumpAndSettle();
    await tester.tap(find.text(Strings.confirm).last);
    await tester.pumpAndSettle();
    expect(
      find.byKey(const ValueKey('reading-in-progress-status')),
      findsOneWidget,
    );
    expect(await database.select(database.readings).get(), hasLength(2));
  });

  readingWidgetTest('marks a book as read with a year and half-star rating', (
    tester,
  ) async {
    await pumpBook(tester);
    await tester.tap(find.byKey(const ValueKey('reading-mark-as-read')));
    await tester.pumpAndSettle();
    await selectMarkReadPrecision(tester, Strings.yearPrecision);
    await tester.tap(find.byKey(const ValueKey('rating-half-left-4')));
    await confirmMarkAsRead(tester);

    final reading = await database.select(database.readings).getSingle();
    expect(reading.finishedAt, DateTime.utc(2026, 1, 1));
    expect(reading.finishedPrecision, 'year');
    expect(reading.ratingHalfStars, 9);
    expect(find.text('${Strings.readingFinishedOn} : 2026'), findsOneWidget);
    expect(find.text(Strings.ratingLabel(9)), findsNWidgets(2));
  });

  readingWidgetTest('marks a book as read with a month', (tester) async {
    await pumpBook(tester);
    await tester.tap(find.byKey(const ValueKey('reading-mark-as-read')));
    await tester.pumpAndSettle();
    await selectMarkReadPrecision(tester, Strings.monthPrecision);
    await confirmMarkAsRead(tester);

    final reading = await database.select(database.readings).getSingle();
    expect(reading.finishedAt, DateTime.utc(2026, 12, 1));
    expect(reading.finishedPrecision, 'month');
    expect(
      find.text('${Strings.readingFinishedOn} : décembre 2026'),
      findsOneWidget,
    );
  });

  readingWidgetTest('marks a book as read with a day', (tester) async {
    await pumpBook(tester);
    await tester.tap(find.byKey(const ValueKey('reading-mark-as-read')));
    await tester.pumpAndSettle();
    await selectMarkReadPrecision(tester, Strings.dayPrecision);
    await confirmMarkAsRead(tester);

    final reading = await database.select(database.readings).getSingle();
    expect(reading.finishedAt, DateTime.utc(2026, 12, 6));
    expect(reading.finishedPrecision, 'day');
    expect(
      find.text('${Strings.readingFinishedOn} : 6 décembre 2026'),
      findsOneWidget,
    );
  });

  readingWidgetTest('history formats all partial date precisions', (
    tester,
  ) async {
    await pumpBook(tester);
    final workId = (await database.select(database.works).getSingle()).id;
    final repository = DriftReadingRepository(database, clock: () => now);
    await repository.markAsRead(
      workId,
      finishedOn: PartialDate(year: 2026, month: 12, day: 6),
    );
    await repository.markAsRead(
      workId,
      finishedOn: PartialDate(year: 2026, month: 12),
    );
    await repository.markAsRead(workId, finishedOn: PartialDate(year: 2026));
    await repository.markAsRead(workId);
    await tester.pumpAndSettle();

    expect(
      find.text('${Strings.readingFinishedOn} : 6 décembre 2026'),
      findsOneWidget,
    );
    expect(
      find.text('${Strings.readingFinishedOn} : décembre 2026'),
      findsOneWidget,
    );
    expect(find.text('${Strings.readingFinishedOn} : 2026'), findsOneWidget);
    expect(
      find.text('${Strings.readingFinishedOn} : ${Strings.unknownDate}'),
      findsOneWidget,
    );
  });

  readingWidgetTest('year selection does not offer a future year', (
    tester,
  ) async {
    await pumpBook(tester);
    await tester.tap(find.byKey(const ValueKey('reading-mark-as-read')));
    await tester.pumpAndSettle();
    await selectMarkReadPrecision(tester, Strings.yearPrecision);
    await tester.tap(find.byKey(const ValueKey('mark-read-year')));
    await tester.pumpAndSettle();

    expect(find.text('2027'), findsNothing);
    expect(find.text('2026'), findsWidgets);
  });

  readingWidgetTest('a borrowed copy can be used to start a reading', (
    tester,
  ) async {
    await pumpBook(tester, pageCount: 120, ownership: 'borrowed');
    await startReading(tester);

    expect(
      find.byKey(const ValueKey('reading-in-progress-status')),
      findsOneWidget,
    );
    expect(await database.select(database.readings).get(), hasLength(1));
  });

  readingWidgetTest('a book without a copy can be read', (tester) async {
    await pumpBook(tester);
    await startReading(tester);

    expect(
      find.byKey(const ValueKey('reading-in-progress-status')),
      findsOneWidget,
    );
    expect(
      (await database.select(database.readings).getSingle()).copyId,
      isNull,
    );
  });

  testWidgets('half-star selector handles both halves accessibly', (
    tester,
  ) async {
    var selectedRating = 0;
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: StatefulBuilder(
            builder: (context, setState) => HalfStarRatingSelector(
              ratingHalfStars: selectedRating,
              onChanged: (rating) {
                setState(() {
                  selectedRating = rating;
                });
              },
            ),
          ),
        ),
      ),
    );
    final semantics = tester.ensureSemantics();
    try {
      await tester.tap(find.byKey(const ValueKey('rating-half-left-0')));
      expect(selectedRating, 1);
      expect(find.bySemanticsLabel('0,5 sur 5'), findsOneWidget);

      await tester.tap(find.byKey(const ValueKey('rating-half-right-0')));
      expect(selectedRating, 2);
      expect(find.bySemanticsLabel('1 sur 5'), findsOneWidget);
    } finally {
      semantics.dispose();
    }
  });
}
