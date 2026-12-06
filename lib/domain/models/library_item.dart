import 'author.dart';
import 'collection.dart';
import 'genre.dart';
import 'reading.dart';
import 'work.dart';

enum LibraryPossessionFlag { possede, pretee, empruntee, enRetard, rendu }

enum LibraryStatus {
  nonLu,
  enCours,
  lu,
  abandonne;

  static LibraryStatus fromReadings(Iterable<Reading> readings) {
    final activeReadings = readings.where(
      (reading) => reading.deletedAt == null,
    );
    if (activeReadings.any(
      (reading) => reading.status == ReadingStatus.inProgress,
    )) {
      return LibraryStatus.enCours;
    }
    if (activeReadings.any(
      (reading) => reading.status == ReadingStatus.finished,
    )) {
      return LibraryStatus.lu;
    }
    if (activeReadings.any(
      (reading) => reading.status == ReadingStatus.abandoned,
    )) {
      return LibraryStatus.abandonne;
    }
    return LibraryStatus.nonLu;
  }
}

class LibraryItem {
  LibraryItem({
    required this.work,
    required List<Author> authors,
    required List<Genre> genres,
    required List<String> isbns,
    required this.status,
    required this.displayedRatingHalfStars,
    required this.currentPage,
    required this.progressPercent,
    required this.lastReadAt,
    required this.createdAt,
    this.isFavorite = false,
    this.possede = false,
    this.pretee = false,
    this.empruntee = false,
    this.enRetard = false,
    this.rendu = false,
    List<String> loanPersonNames = const [],
    List<String> lentPersonNames = const [],
    List<String> borrowedPersonNames = const [],
    this.nextDueOn,
    this.nextLentDueOn,
    this.nextBorrowedDueOn,
    List<Collection> collections = const [],
  }) : authors = List.unmodifiable(authors),
       genres = List.unmodifiable(genres),
       isbns = List.unmodifiable(isbns),
       collections = List.unmodifiable(collections),
       loanPersonNames = List.unmodifiable(loanPersonNames),
       lentPersonNames = List.unmodifiable(lentPersonNames),
       borrowedPersonNames = List.unmodifiable(borrowedPersonNames);

  final Work work;
  final List<Author> authors;
  final List<Genre> genres;
  final List<String> isbns;
  final LibraryStatus status;
  final int? displayedRatingHalfStars;
  final int? currentPage;
  final double? progressPercent;
  final DateTime? lastReadAt;
  final DateTime createdAt;
  final bool isFavorite;
  final bool possede;
  final bool pretee;
  final bool empruntee;
  final bool enRetard;
  final bool rendu;
  final List<String> loanPersonNames;
  final List<String> lentPersonNames;
  final List<String> borrowedPersonNames;
  final DateTime? nextDueOn;
  final DateTime? nextLentDueOn;
  final DateTime? nextBorrowedDueOn;
  final List<Collection> collections;

  bool hasPossessionFlag(LibraryPossessionFlag flag) => switch (flag) {
    LibraryPossessionFlag.possede => possede,
    LibraryPossessionFlag.pretee => pretee,
    LibraryPossessionFlag.empruntee => empruntee,
    LibraryPossessionFlag.enRetard => enRetard,
    LibraryPossessionFlag.rendu => rendu,
  };
}

DateTime? latestFinishedDateForWork(Iterable<Reading> readings) {
  Reading? latest;
  for (final reading in readings) {
    if (reading.deletedAt != null || reading.status != ReadingStatus.finished) {
      continue;
    }
    if (latest == null || _compareReadingRecency(reading, latest) > 0) {
      latest = reading;
    }
  }
  return latest?.finishedOn?.storedDate;
}

int _compareReadingRecency(Reading left, Reading right) {
  final leftFinish = left.finishedOn?.storedDate;
  final rightFinish = right.finishedOn?.storedDate;
  if (leftFinish != null && rightFinish != null) {
    final finishOrder = leftFinish.compareTo(rightFinish);
    if (finishOrder != 0) {
      return finishOrder;
    }
  } else if (leftFinish != null || rightFinish != null) {
    return leftFinish == null ? -1 : 1;
  }
  final leftStart = left.startedOn;
  final rightStart = right.startedOn;
  if (leftStart != null && rightStart != null) {
    final startOrder = leftStart.compareTo(rightStart);
    if (startOrder != 0) {
      return startOrder;
    }
  } else if (leftStart != null || rightStart != null) {
    return leftStart == null ? -1 : 1;
  }
  final createdOrder = left.createdAt.compareTo(right.createdAt);
  return createdOrder != 0 ? createdOrder : left.id.compareTo(right.id);
}
