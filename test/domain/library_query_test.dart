import 'package:bookshelf/domain/models/author.dart';
import 'package:bookshelf/domain/models/genre.dart';
import 'package:bookshelf/domain/models/library_item.dart';
import 'package:bookshelf/domain/models/library_query.dart';
import 'package:bookshelf/domain/models/work.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  final oldDate = DateTime.utc(2024);
  final newDate = DateTime.utc(2026);
  final fantasy = _genre('fantasy', 'Fantasy');
  final history = _genre('history', 'Histoire');

  test('filters by every search word across text fields', () {
    final titleMatch = _item('title', 'Une œuvre ancienne');
    final authorMatch = _item(
      'author',
      'Le voyage',
      authors: [_author('author-1', 'Mircea Eliade')],
    );
    final genreMatch = _item(
      'genre',
      'Chroniques',
      genres: [_genre('romance', 'Roman historique')],
    );

    expect(
      filterAndSortLibraryItems([
        titleMatch,
        authorMatch,
        genreMatch,
      ], LibraryQuery(text: 'ancienne œuvre')).map((item) => item.work.id),
      ['title'],
    );
    expect(
      filterAndSortLibraryItems([
        titleMatch,
        authorMatch,
        genreMatch,
      ], LibraryQuery(text: 'mircea eliade')).map((item) => item.work.id),
      ['author'],
    );
    expect(
      filterAndSortLibraryItems([
        titleMatch,
        authorMatch,
        genreMatch,
      ], LibraryQuery(text: 'roman historique')).map((item) => item.work.id),
      ['genre'],
    );
  });

  test('search is insensitive to accents and ligatures', () {
    final eliade = _item(
      'eliade',
      'Un livre',
      authors: [_author('author', 'Éliade')],
    );
    final oeuvre = _item('oeuvre', 'Œuvre');

    expect(
      filterAndSortLibraryItems([
        eliade,
        oeuvre,
      ], LibraryQuery(text: 'eliade')).map((item) => item.work.id),
      ['eliade'],
    );
    expect(
      filterAndSortLibraryItems([
        eliade,
        oeuvre,
      ], LibraryQuery(text: 'oeuvre')).map((item) => item.work.id),
      ['oeuvre'],
    );
  });

  test('searching an ISBN-10 finds the stored ISBN-13', () {
    final item = _item('isbn', 'Sans titre', isbns: ['9780306406157']);

    expect(
      filterAndSortLibraryItems([
        item,
      ], LibraryQuery(text: '0-306-40615-2')).map((match) => match.work.id),
      ['isbn'],
    );
  });

  test('filters by selected statuses', () {
    final unread = _item('unread', 'A', status: LibraryStatus.nonLu);
    final read = _item('read', 'B', status: LibraryStatus.lu);

    expect(
      filterAndSortLibraryItems(
        [unread, read],
        LibraryQuery(statuses: {LibraryStatus.lu}),
      ).map((item) => item.work.id),
      ['read'],
    );
    expect(
      filterAndSortLibraryItems([
        unread,
        read,
      ], LibraryQuery()).map((item) => item.work.id),
      ['unread', 'read'],
    );
  });

  test('matches at least one selected possession flag', () {
    final possessed = _item('possessed', 'A', possede: true);
    final overdue = _item('overdue', 'B', enRetard: true);
    final unrelated = _item('unrelated', 'C');

    expect(
      filterAndSortLibraryItems(
        [possessed, overdue, unrelated],
        LibraryQuery(
          possessionFlags: {
            LibraryPossessionFlag.possede,
            LibraryPossessionFlag.enRetard,
          },
        ),
      ).map((item) => item.work.id),
      ['possessed', 'overdue'],
    );
  });

  test('searches current loan person names with accent normalization', () {
    final item = _item(
      'loan',
      'Sans rapport',
      loanPersonNames: ['Élodie Martin'],
    );

    expect(
      filterAndSortLibraryItems([
        item,
      ], LibraryQuery(text: 'elodie martin')).map((match) => match.work.id),
      ['loan'],
    );
  });

  test('filters by at least one selected genre', () {
    final fantasyItem = _item('fantasy', 'A', genres: [fantasy]);
    final bothGenres = _item('both', 'B', genres: [fantasy, history]);
    final historyItem = _item('history', 'C', genres: [history]);

    expect(
      filterAndSortLibraryItems(
        [fantasyItem, bothGenres, historyItem],
        LibraryQuery(genreIds: {'fantasy', 'history'}),
      ).map((item) => item.work.id).toSet(),
      {'fantasy', 'both', 'history'},
    );
    expect(
      filterAndSortLibraryItems(
        [fantasyItem, bothGenres, historyItem],
        LibraryQuery(genreIds: {'fantasy'}),
      ).map((item) => item.work.id).toSet(),
      {'fantasy', 'both'},
    );
  });

  test('minimum rating excludes unrated works and lower ratings', () {
    final low = _item('low', 'A', rating: 4);
    final high = _item('high', 'B', rating: 8);
    final unrated = _item('unrated', 'C');

    expect(
      filterAndSortLibraryItems([
        low,
        high,
        unrated,
      ], LibraryQuery(minimumRatingHalfStars: 5)).map((item) => item.work.id),
      ['high'],
    );
  });

  test('favorites-only combines with other filters using AND', () {
    final favoriteRead = _item(
      'favorite-read',
      'A',
      isFavorite: true,
      status: LibraryStatus.lu,
    );
    final nonFavoriteRead = _item(
      'non-favorite-read',
      'B',
      status: LibraryStatus.lu,
    );
    final favoriteUnread = _item('favorite-unread', 'C', isFavorite: true);

    expect(
      filterAndSortLibraryItems(
        [favoriteRead, nonFavoriteRead, favoriteUnread],
        LibraryQuery(favoritesOnly: true, statuses: {LibraryStatus.lu}),
      ).map((item) => item.work.id),
      ['favorite-read'],
    );
  });

  test('combines text, status, genre, and minimum-rating filters', () {
    final match = _item(
      'match',
      'Les étoiles',
      status: LibraryStatus.lu,
      genres: [fantasy],
      rating: 9,
    );
    final wrongStatus = _item(
      'status',
      'Les étoiles',
      status: LibraryStatus.enCours,
      genres: [fantasy],
      rating: 9,
    );
    final wrongGenre = _item(
      'genre',
      'Les étoiles',
      status: LibraryStatus.lu,
      genres: [history],
      rating: 9,
    );
    final lowRating = _item(
      'rating',
      'Les étoiles',
      status: LibraryStatus.lu,
      genres: [fantasy],
      rating: 4,
    );

    expect(
      filterAndSortLibraryItems(
        [match, wrongStatus, wrongGenre, lowRating],
        LibraryQuery(
          text: 'etoiles',
          statuses: {LibraryStatus.lu},
          genreIds: {'fantasy'},
          minimumRatingHalfStars: 8,
        ),
      ).map((item) => item.work.id),
      ['match'],
    );
  });

  test('sorts titles A-Z and Z-A with deterministic ties', () {
    final zulu = _item('z', 'Zulu');
    final beta2 = _item('b2', 'Beta');
    final beta1 = _item('b1', 'Beta');

    expect(
      filterAndSortLibraryItems([
        zulu,
        beta2,
        beta1,
      ], LibraryQuery()).map((item) => item.work.id),
      ['b1', 'b2', 'z'],
    );
    expect(
      filterAndSortLibraryItems(
        [zulu, beta2, beta1],
        LibraryQuery(sort: LibrarySort.titleDescending),
      ).map((item) => item.work.id),
      ['z', 'b1', 'b2'],
    );
  });

  test('sorts recently added before older items', () {
    final old = _item('old', 'Ancien', createdAt: oldDate);
    final recent = _item('recent', 'Récent', createdAt: newDate);

    expect(
      filterAndSortLibraryItems(
        [old, recent],
        LibraryQuery(sort: LibrarySort.recentlyAdded),
      ).map((item) => item.work.id),
      ['recent', 'old'],
    );
  });

  test('sorts highest rating first and unrated items last', () {
    final low = _item('low', 'A', rating: 3);
    final high = _item('high', 'Z', rating: 10);
    final same = _item('same', 'B', rating: 10);
    final absent = _item('absent', 'C');

    expect(
      filterAndSortLibraryItems(
        [low, high, absent, same],
        LibraryQuery(sort: LibrarySort.highestRated),
      ).map((item) => item.work.id),
      ['same', 'high', 'low', 'absent'],
    );
  });

  test('sorts recently read first and undated items last', () {
    final older = _item('older', 'A', lastReadAt: DateTime.utc(2025));
    final newer = _item('newer', 'Z', lastReadAt: DateTime.utc(2026));
    final undated = _item('undated', 'B');

    expect(
      filterAndSortLibraryItems(
        [older, undated, newer],
        LibraryQuery(sort: LibrarySort.recentlyRead),
      ).map((item) => item.work.id),
      ['newer', 'older', 'undated'],
    );
  });

  test('returns an empty list for empty input', () {
    expect(filterAndSortLibraryItems([], LibraryQuery()), isEmpty);
  });
}

LibraryItem _item(
  String id,
  String title, {
  List<Author> authors = const [],
  List<Genre> genres = const [],
  List<String> isbns = const [],
  LibraryStatus status = LibraryStatus.nonLu,
  int? rating,
  DateTime? createdAt,
  DateTime? lastReadAt,
  bool possede = false,
  bool enRetard = false,
  bool isFavorite = false,
  List<String> loanPersonNames = const [],
}) {
  final created = createdAt ?? DateTime.utc(2024);
  return LibraryItem(
    work: Work(
      id: id,
      title: title,
      summary: null,
      authors: authors,
      genres: genres,
      createdAt: created,
      updatedAt: created,
      isFavorite: isFavorite,
    ),
    authors: authors,
    genres: genres,
    isbns: isbns,
    status: status,
    displayedRatingHalfStars: rating,
    currentPage: null,
    progressPercent: null,
    lastReadAt: lastReadAt,
    createdAt: created,
    isFavorite: isFavorite,
    possede: possede,
    enRetard: enRetard,
    loanPersonNames: loanPersonNames,
  );
}

Author _author(String id, String name) => Author(
  id: id,
  name: name,
  createdAt: DateTime.utc(2024),
  updatedAt: DateTime.utc(2024),
);

Genre _genre(String id, String name) => Genre(
  id: id,
  name: name,
  createdAt: DateTime.utc(2024),
  updatedAt: DateTime.utc(2024),
);
