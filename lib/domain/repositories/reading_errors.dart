abstract class ReadingRepositoryException implements Exception {
  const ReadingRepositoryException(this.message);

  final String message;

  @override
  String toString() => message;
}

final class ReadingNotFoundException extends ReadingRepositoryException {
  const ReadingNotFoundException(String readingId)
    : super('Reading "$readingId" was not found.');
}

final class ReadingAlreadyInProgressException
    extends ReadingRepositoryException {
  const ReadingAlreadyInProgressException(String workId)
    : super('Work "$workId" already has a reading in progress.');
}

final class ReadingNotInProgressException extends ReadingRepositoryException {
  const ReadingNotInProgressException(String readingId)
    : super('Reading "$readingId" is not in progress.');
}

final class ReadingNotFinishedException extends ReadingRepositoryException {
  const ReadingNotFinishedException(String readingId)
    : super('Reading "$readingId" is not finished.');
}

final class InvalidReadingDateRangeException
    extends ReadingRepositoryException {
  const InvalidReadingDateRangeException()
    : super('The end date must not be before the start date.');
}

final class ReadingDateInFutureException extends ReadingRepositoryException {
  const ReadingDateInFutureException()
    : super('A reading date must not be in the future.');
}

final class InvalidReadingPageException extends ReadingRepositoryException {
  const InvalidReadingPageException(int currentPage, int? pageCount)
    : super(
        pageCount == null
            ? 'Page $currentPage is invalid.'
            : 'Page $currentPage is invalid for $pageCount pages.',
      );
}

final class InvalidReadingRatingException extends ReadingRepositoryException {
  const InvalidReadingRatingException(int ratingHalfStars)
    : super('Rating $ratingHalfStars is outside the range 1 through 10.');
}

final class WorkNotFoundException extends ReadingRepositoryException {
  const WorkNotFoundException(String workId)
    : super('Work "$workId" was not found.');
}
