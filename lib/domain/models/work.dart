import 'author.dart';
import 'genre.dart';

class Work {
  Work({
    required this.id,
    required this.title,
    required this.summary,
    required List<Author> authors,
    required List<Genre> genres,
    required this.createdAt,
    required this.updatedAt,
    this.isFavorite = false,
    this.deletedAt,
  }) : authors = List.unmodifiable(authors),
       genres = List.unmodifiable(genres);

  final String id;
  final String title;
  final String? summary;
  final List<Author> authors;
  final List<Genre> genres;
  final DateTime createdAt;
  final DateTime updatedAt;
  final bool isFavorite;
  final DateTime? deletedAt;

  Work copyWith({
    String? title,
    String? summary,
    List<Author>? authors,
    List<Genre>? genres,
    DateTime? updatedAt,
    bool? isFavorite,
    DateTime? deletedAt,
  }) {
    return Work(
      id: id,
      title: title ?? this.title,
      summary: summary ?? this.summary,
      authors: authors ?? this.authors,
      genres: genres ?? this.genres,
      createdAt: createdAt,
      updatedAt: updatedAt ?? this.updatedAt,
      isFavorite: isFavorite ?? this.isFavorite,
      deletedAt: deletedAt ?? this.deletedAt,
    );
  }
}
