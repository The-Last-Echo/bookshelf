import '../partial_date.dart';

enum ReadingStatus {
  inProgress('in_progress'),
  finished('finished'),
  abandoned('abandoned');

  const ReadingStatus(this.databaseValue);

  final String databaseValue;

  static ReadingStatus fromDatabaseValue(String value) {
    return ReadingStatus.values.firstWhere(
      (status) => status.databaseValue == value,
    );
  }
}

class Reading {
  const Reading({
    required this.id,
    required this.workId,
    required this.copyId,
    required this.startedOn,
    required this.finishedOn,
    required this.status,
    required this.ratingHalfStars,
    required this.createdAt,
    required this.updatedAt,
    this.deletedAt,
  });

  final String id;
  final String workId;
  final String? copyId;
  final DateTime? startedOn;
  final PartialDate? finishedOn;
  final ReadingStatus status;
  final int? ratingHalfStars;
  final DateTime createdAt;
  final DateTime updatedAt;
  final DateTime? deletedAt;
}

int? displayedRatingForWork(Iterable<Reading> readings) {
  final eligibleReadings = readings.where(
    (reading) =>
        reading.deletedAt == null &&
        reading.status == ReadingStatus.finished &&
        reading.ratingHalfStars != null,
  );
  final latest = eligibleReadings.fold<Reading?>(null, (current, candidate) {
    if (current == null || _compareRatingRecency(candidate, current) > 0) {
      return candidate;
    }
    return current;
  });
  return latest?.ratingHalfStars;
}

int _compareRatingRecency(Reading left, Reading right) {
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
  final startOrder = _compareNullableDates(left.startedOn, right.startedOn);
  if (startOrder != 0) {
    return startOrder;
  }
  final createdOrder = left.createdAt.compareTo(right.createdAt);
  return createdOrder != 0 ? createdOrder : left.id.compareTo(right.id);
}

int compareReadingsNewestFirst(Reading left, Reading right) {
  final leftDate = left.startedOn ?? left.finishedOn?.storedDate;
  final rightDate = right.startedOn ?? right.finishedOn?.storedDate;
  final dateOrder = _compareNullableDates(rightDate, leftDate);
  if (dateOrder != 0) {
    return dateOrder;
  }
  final createdOrder = right.createdAt.compareTo(left.createdAt);
  return createdOrder != 0 ? createdOrder : right.id.compareTo(left.id);
}

int _compareNullableDates(DateTime? left, DateTime? right) {
  if (left == null || right == null) {
    if (left == null && right == null) {
      return 0;
    }
    return left == null ? -1 : 1;
  }
  return left.compareTo(right);
}
