import 'library_item.dart';
import 'loan.dart';
import 'reading.dart';

class StatisticsReading {
  const StatisticsReading({required this.reading, required this.pageCount});

  final Reading reading;
  final int? pageCount;
}

class StatisticsWork {
  StatisticsWork({
    required this.id,
    required List<String> genreNames,
    required List<StatisticsReading> readings,
  }) : genreNames = List.unmodifiable(genreNames),
       readings = List.unmodifiable(readings);

  final String id;
  final List<String> genreNames;
  final List<StatisticsReading> readings;
}

class StatisticsSnapshot {
  StatisticsSnapshot({
    required List<StatisticsWork> works,
    required List<Loan> activeLoans,
  }) : works = List.unmodifiable(works),
       activeLoans = List.unmodifiable(activeLoans);

  final List<StatisticsWork> works;
  final List<Loan> activeLoans;
}

class StatisticsStatusCount {
  const StatisticsStatusCount({required this.status, required this.count});

  final LibraryStatus status;
  final int count;
}

class StatisticsYearCount {
  const StatisticsYearCount({required this.year, required this.count});

  final int? year;
  final int count;
}

class StatisticsGenreCount {
  const StatisticsGenreCount({required this.name, required this.workCount});

  final String name;
  final int workCount;
}

class LibraryStatistics {
  LibraryStatistics({
    required this.totalWorks,
    required List<StatisticsStatusCount> statusCounts,
    required List<StatisticsYearCount> finishedReadingsByYear,
    required this.averageRatingOutOfFive,
    required this.ratedWorkCount,
    required this.pagesRead,
    required this.readingsWithoutPageCount,
    required List<StatisticsGenreCount> mostPresentGenres,
    required this.ongoingLentLoans,
    required this.ongoingBorrowedLoans,
    required this.overdueLoans,
  }) : statusCounts = List.unmodifiable(statusCounts),
       finishedReadingsByYear = List.unmodifiable(finishedReadingsByYear),
       mostPresentGenres = List.unmodifiable(mostPresentGenres);

  final int totalWorks;
  final List<StatisticsStatusCount> statusCounts;
  final List<StatisticsYearCount> finishedReadingsByYear;
  final double? averageRatingOutOfFive;
  final int ratedWorkCount;
  final int pagesRead;
  final int readingsWithoutPageCount;
  final List<StatisticsGenreCount> mostPresentGenres;
  final int ongoingLentLoans;
  final int ongoingBorrowedLoans;
  final int overdueLoans;

  bool get isEmpty => totalWorks == 0;
}

LibraryStatistics calculateLibraryStatistics(
  StatisticsSnapshot snapshot, {
  required DateTime today,
}) {
  final statusCounts = {for (final status in LibraryStatus.values) status: 0};
  final finishedByYear = <int?, int>{};
  final genreWorkCounts = <String, int>{};
  var ratingSum = 0;
  var ratedWorkCount = 0;
  var pagesRead = 0;
  var readingsWithoutPageCount = 0;

  for (final work in snapshot.works) {
    final readings = work.readings.map((item) => item.reading).toList();
    statusCounts.update(
      LibraryStatus.fromReadings(readings),
      (count) => count + 1,
    );

    final displayedRating = displayedRatingForWork(readings);
    if (displayedRating != null) {
      ratingSum += displayedRating;
      ratedWorkCount++;
    }

    for (final genreName in work.genreNames.toSet()) {
      genreWorkCounts.update(
        genreName,
        (count) => count + 1,
        ifAbsent: () => 1,
      );
    }

    for (final item in work.readings) {
      final reading = item.reading;
      if (reading.deletedAt != null ||
          reading.status != ReadingStatus.finished) {
        continue;
      }
      final year = reading.finishedOn?.year;
      finishedByYear.update(year, (count) => count + 1, ifAbsent: () => 1);
      final pageCount = item.pageCount;
      if (pageCount != null && pageCount > 0) {
        pagesRead += pageCount;
      } else {
        readingsWithoutPageCount++;
      }
    }
  }

  final sortedYears = finishedByYear.keys.toList()
    ..sort((left, right) {
      if (left == null || right == null) {
        if (left == null && right == null) return 0;
        return left == null ? 1 : -1;
      }
      return right.compareTo(left);
    });
  final finishedReadingsByYear = [
    for (final year in sortedYears)
      StatisticsYearCount(year: year, count: finishedByYear[year]!),
  ];
  final sortedGenres = genreWorkCounts.entries.toList()
    ..sort((left, right) {
      final countOrder = right.value.compareTo(left.value);
      return countOrder != 0 ? countOrder : left.key.compareTo(right.key);
    });
  final mostPresentGenres = [
    for (final genre in sortedGenres.take(5))
      StatisticsGenreCount(name: genre.key, workCount: genre.value),
  ];

  var ongoingLentLoans = 0;
  var ongoingBorrowedLoans = 0;
  var overdueLoans = 0;
  for (final loan in snapshot.activeLoans) {
    if (loan.returnedOn != null) continue;
    switch (loan.direction) {
      case LoanDirection.lent:
        ongoingLentLoans++;
      case LoanDirection.borrowed:
        ongoingBorrowedLoans++;
    }
    if (loan.statusOn(today) == LoanStatus.enRetard) {
      overdueLoans++;
    }
  }

  final averageRatingOutOfFive = ratedWorkCount == 0
      ? null
      : ((ratingSum / ratedWorkCount / 2 * 10).roundToDouble() / 10);

  return LibraryStatistics(
    totalWorks: snapshot.works.length,
    statusCounts: [
      for (final status in LibraryStatus.values)
        StatisticsStatusCount(status: status, count: statusCounts[status]!),
    ],
    finishedReadingsByYear: finishedReadingsByYear,
    averageRatingOutOfFive: averageRatingOutOfFive,
    ratedWorkCount: ratedWorkCount,
    pagesRead: pagesRead,
    readingsWithoutPageCount: readingsWithoutPageCount,
    mostPresentGenres: mostPresentGenres,
    ongoingLentLoans: ongoingLentLoans,
    ongoingBorrowedLoans: ongoingBorrowedLoans,
    overdueLoans: overdueLoans,
  );
}
