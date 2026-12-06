import 'copy.dart';
import 'edition.dart';
import 'work.dart';

class WorkDetail {
  WorkDetail({required this.work, required List<EditionDetail> editions})
    : editions = List.unmodifiable(editions);

  final Work work;
  final List<EditionDetail> editions;
}

class EditionDetail {
  EditionDetail({required this.edition, required List<Copy> copies})
    : copies = List.unmodifiable(copies);

  final Edition edition;
  final List<Copy> copies;
}
