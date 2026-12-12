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

final class EditionNotFoundException extends WorkRepositoryException {
  const EditionNotFoundException(String editionId)
    : super('Edition "$editionId" was not found or is deleted.');
}

final class WorkCopyNotFoundException extends WorkRepositoryException {
  const WorkCopyNotFoundException(String copyId)
    : super('Copy "$copyId" was not found or is deleted.');
}

final class EditionIsbnConflictException extends WorkRepositoryException {
  const EditionIsbnConflictException(String isbn)
    : super('ISBN "$isbn" already belongs to another active edition.');
}

final class CopyHasActiveLoanException extends WorkRepositoryException {
  const CopyHasActiveLoanException(String copyId)
    : super('Copy "$copyId" has a loan in progress.');
}

final class EditionHasActiveLoanException extends WorkRepositoryException {
  const EditionHasActiveLoanException(String editionId)
    : super('Edition "$editionId" has a copy with a loan in progress.');
}

final class LastEditionCannotBeDeletedException
    extends WorkRepositoryException {
  const LastEditionCannotBeDeletedException(String workId)
    : super('The last active edition of work "$workId" cannot be deleted.');
}

final class EditionParentWorkDeletedException extends WorkRepositoryException {
  const EditionParentWorkDeletedException(String workId)
    : super('Edition parent work "$workId" is deleted.');
}

final class CopyParentEditionDeletedException extends WorkRepositoryException {
  const CopyParentEditionDeletedException(String editionId)
    : super('Copy parent edition "$editionId" is deleted.');
}
