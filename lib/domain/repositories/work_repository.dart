import '../models/copy.dart';
import '../models/edition.dart';
import '../models/work.dart';
import '../models/work_detail.dart';
import '../models/library_item.dart';

abstract interface class WorkRepository {
  Future<Work> createWork({
    required String title,
    required List<String> authors,
    required List<String> genres,
    required String? summary,
    EditionDraft? edition,
    CopyDraft? copy,
  });

  Future<Work?> getWork(String id);

  Stream<List<Work>> watchWorks();

  Stream<List<LibraryItem>> watchLibraryItems();

  Stream<WorkDetail?> watchWork(String id);

  Future<List<Work>> searchWorks(String text);

  Future<Edition?> findEditionByIsbn(String isbn);

  Future<Copy> addCopy(String editionId, CopyDraft copy);

  Future<Edition> addEdition(
    String workId,
    EditionDraft edition, {
    CopyDraft? copy,
  });

  Future<Edition> updateEdition(
    String editionId, {
    required String? isbn,
    required String? publisher,
    required int? pageCount,
    required String? language,
  });

  Future<Copy> updateCopy(String copyId, CopyDetailsDraft details);

  Future<int> softDeleteEdition(String editionId);

  Future<void> restoreEdition(String editionId);

  Future<void> softDeleteCopy(String copyId);

  Future<void> restoreCopy(String copyId);

  Future<Work> updateWork(
    Work work, {
    List<String>? authors,
    List<String>? genres,
  });

  Future<void> setFavorite(String workId, bool isFavorite);

  Future<void> softDeleteWork(String id);

  Future<void> restoreWork(String id);
}
