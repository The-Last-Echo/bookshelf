import 'package:bookshelf/domain/models/author.dart';
import 'package:bookshelf/domain/models/collection.dart';
import 'package:bookshelf/domain/models/genre.dart';
import 'package:bookshelf/domain/models/library_item.dart';
import 'package:bookshelf/domain/models/library_query.dart';
import 'package:bookshelf/domain/models/work.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('matches at least one selected collection', () {
    final romance = _item(
      'romance',
      'Roman',
      collections: [_collection('c1', 'Été'), _collection('c2', 'Hiver')],
    );
    final history = _item(
      'history',
      'Histoire',
      collections: [_collection('c2', 'Hiver')],
    );
    final uncollected = _item('uncollected', 'Sans collection');

    expect(
      filterAndSortLibraryItems(
        [romance, history, uncollected],
        LibraryQuery(collectionIds: {'c1', 'c2'}),
      ).map((item) => item.work.id).toSet(),
      {'romance', 'history'},
    );
    expect(
      filterAndSortLibraryItems([
        romance,
        history,
        uncollected,
      ], LibraryQuery(collectionIds: {'c1'})).map((item) => item.work.id),
      ['romance'],
    );
  });

  test('combines collection and other filters with AND', () {
    final match = _item(
      'match',
      'Roman préféré',
      genre: _genre('g1', 'Roman'),
      collections: [_collection('c1', 'Favoris')],
    );
    final wrongCollection = _item(
      'collection',
      'Roman choisi',
      genre: _genre('g1', 'Roman'),
      collections: [_collection('c2', 'À lire')],
    );
    final wrongGenre = _item(
      'genre',
      'Livre préféré',
      genre: _genre('g2', 'Essai'),
      collections: [_collection('c1', 'Favoris')],
    );

    expect(
      filterAndSortLibraryItems(
        [match, wrongCollection, wrongGenre],
        LibraryQuery(text: 'préféré', genreIds: {'g1'}, collectionIds: {'c1'}),
      ).map((item) => item.work.id),
      ['match'],
    );
  });
}

LibraryItem _item(
  String id,
  String title, {
  Genre? genre,
  List<Collection> collections = const [],
}) {
  final date = DateTime.utc(2026);
  final genres = genre == null ? <Genre>[] : [genre];
  return LibraryItem(
    work: Work(
      id: id,
      title: title,
      summary: null,
      authors: const [],
      genres: genres,
      createdAt: date,
      updatedAt: date,
    ),
    authors: const <Author>[],
    genres: genres,
    isbns: const [],
    status: LibraryStatus.nonLu,
    displayedRatingHalfStars: null,
    currentPage: null,
    progressPercent: null,
    lastReadAt: null,
    createdAt: date,
    collections: collections,
  );
}

Genre _genre(String id, String name) => Genre(
  id: id,
  name: name,
  createdAt: DateTime.utc(2026),
  updatedAt: DateTime.utc(2026),
);

Collection _collection(String id, String name) => Collection(
  id: id,
  name: name,
  createdAt: DateTime.utc(2026),
  updatedAt: DateTime.utc(2026),
);
