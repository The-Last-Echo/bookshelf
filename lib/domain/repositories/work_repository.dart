import '../models/copy.dart';
import '../models/edition.dart';
import '../models/work.dart';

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

  Future<List<Work>> searchWorks(String text);

  Future<Edition?> findEditionByIsbn(String isbn);

  Future<Work> updateWork(Work work);

  Future<void> softDeleteWork(String id);
}
