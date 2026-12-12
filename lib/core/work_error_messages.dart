import '../domain/repositories/work_errors.dart';
import 'strings.dart';

String workErrorMessage(Object error) {
  if (error is EditionIsbnConflictException) {
    return Strings.editionIsbnConflict;
  }
  if (error is CopyHasActiveLoanException) {
    return Strings.copyHasActiveLoan;
  }
  if (error is EditionHasActiveLoanException) {
    return Strings.editionHasActiveLoan;
  }
  if (error is LastEditionCannotBeDeletedException) {
    return Strings.lastEditionCannotBeDeleted;
  }
  if (error is CopyParentEditionDeletedException) {
    return Strings.copyParentEditionDeleted;
  }
  if (error is EditionParentWorkDeletedException) {
    return Strings.editionParentWorkDeleted;
  }
  if (error is EditionNotFoundException || error is WorkCopyNotFoundException) {
    return Strings.workItemNotFound;
  }
  return Strings.editionCopyOperationFailed;
}
