abstract class WorkRepositoryException implements Exception {
  const WorkRepositoryException(this.message);

  final String message;

  @override
  String toString() => message;
}

final class WorkNotFoundException extends WorkRepositoryException {
  const WorkNotFoundException(String workId)
    : super('Work "$workId" was not found or is deleted.');
}
