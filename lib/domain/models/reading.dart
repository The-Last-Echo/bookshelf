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
  final DateTime startedOn;
  final DateTime? finishedOn;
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
        reading.finishedOn != null &&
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
  final finishOrder = left.finishedOn!.compareTo(right.finishedOn!);
  if (finishOrder != 0) {
    return finishOrder;
  }
  final startOrder = left.startedOn.compareTo(right.startedOn);
  if (startOrder != 0) {
    return startOrder;
  }
  return left.createdAt.compareTo(right.createdAt);
}
