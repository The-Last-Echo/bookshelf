import '../partial_date.dart';
import '../models/reading.dart';
import '../models/reading_progress_entry.dart';
import '../models/reading_with_progress.dart';

abstract interface class ReadingRepository {
  Future<Reading> startReading(String workId, DateTime startedOn);

  Future<Reading> markAsRead(
    String workId, {
    PartialDate? finishedOn,
    DateTime? startedOn,
    int? ratingHalfStars,
  });

  Future<ReadingProgressEntry> recordProgress(
    String readingId,
    int currentPage,
  );

  Future<Reading> finishReading(
    String readingId,
    DateTime finishedOn, {
    int? ratingHalfStars,
  });

  Future<Reading> abandonReading(String readingId, DateTime endedOn);

  Future<Reading> setRating(String readingId, int? ratingHalfStars);

  Future<void> deleteReading(String readingId);

  Stream<List<ReadingWithProgress>> watchReadings(String workId);
}
