import '../isbn.dart';
import 'library_item.dart';

enum LibrarySort {
  titleAscending,
  titleDescending,
  recentlyAdded,
  highestRated,
  recentlyRead,
}

class LibraryQuery {
  LibraryQuery({
    this.text = '',
    Set<LibraryStatus> statuses = const {},
    Set<LibraryPossessionFlag> possessionFlags = const {},
    Set<String> genreIds = const {},
    Set<String> collectionIds = const {},
    this.favoritesOnly = false,
    this.minimumRatingHalfStars,
    this.sort = LibrarySort.titleAscending,
  }) : statuses = Set.unmodifiable(statuses),
       possessionFlags = Set.unmodifiable(possessionFlags),
       genreIds = Set.unmodifiable(genreIds),
       collectionIds = Set.unmodifiable(collectionIds) {
    if (minimumRatingHalfStars != null &&
        (minimumRatingHalfStars! < 1 || minimumRatingHalfStars! > 10)) {
      throw ArgumentError.value(
        minimumRatingHalfStars,
        'minimumRatingHalfStars',
        'Must be between 1 and 10 half-stars.',
      );
    }
  }

  final String text;
  final Set<LibraryStatus> statuses;
  final Set<LibraryPossessionFlag> possessionFlags;
  final Set<String> genreIds;
  final Set<String> collectionIds;
  final bool favoritesOnly;
  final int? minimumRatingHalfStars;
  final LibrarySort sort;

  LibraryQuery copyWith({
    String? text,
    Set<LibraryStatus>? statuses,
    Set<LibraryPossessionFlag>? possessionFlags,
    Set<String>? genreIds,
    Set<String>? collectionIds,
    bool? favoritesOnly,
    int? minimumRatingHalfStars,
    bool clearMinimumRating = false,
    LibrarySort? sort,
  }) {
    return LibraryQuery(
      text: text ?? this.text,
      statuses: statuses ?? this.statuses,
      possessionFlags: possessionFlags ?? this.possessionFlags,
      genreIds: genreIds ?? this.genreIds,
      collectionIds: collectionIds ?? this.collectionIds,
      favoritesOnly: favoritesOnly ?? this.favoritesOnly,
      minimumRatingHalfStars: clearMinimumRating
          ? null
          : minimumRatingHalfStars ?? this.minimumRatingHalfStars,
      sort: sort ?? this.sort,
    );
  }
}

List<LibraryItem> filterAndSortLibraryItems(
  Iterable<LibraryItem> items,
  LibraryQuery query,
) {
  final words = _searchWords(query.text);
  final matches = items.where((item) {
    if (query.statuses.isNotEmpty && !query.statuses.contains(item.status)) {
      return false;
    }
    if (query.possessionFlags.isNotEmpty &&
        !query.possessionFlags.any(item.hasPossessionFlag)) {
      return false;
    }
    if (query.genreIds.isNotEmpty &&
        !item.genres.any((genre) => query.genreIds.contains(genre.id))) {
      return false;
    }
    if (query.collectionIds.isNotEmpty &&
        !item.collections.any(
          (collection) => query.collectionIds.contains(collection.id),
        )) {
      return false;
    }
    if (query.favoritesOnly && !item.isFavorite) {
      return false;
    }
    final minimumRating = query.minimumRatingHalfStars;
    if (minimumRating != null &&
        (item.displayedRatingHalfStars == null ||
            item.displayedRatingHalfStars! < minimumRating)) {
      return false;
    }
    return words.every((word) => _matchesWord(item, word));
  }).toList();

  matches.sort((left, right) => _compareItems(left, right, query.sort));
  return matches;
}

List<String> _searchWords(String text) =>
    normalizeLibrarySearchText(text)
        .split(RegExp(r'\s+'))
        .where((word) => word.isNotEmpty)
        .toList();

bool _matchesWord(LibraryItem item, String word) {
  if (normalizeLibrarySearchText(item.work.title).contains(word) ||
      item.authors.any(
        (author) => normalizeLibrarySearchText(author.name).contains(word),
      ) ||
      item.genres.any(
        (genre) => normalizeLibrarySearchText(genre.name).contains(word),
      ) ||
      item.loanPersonNames.any(
        (name) => normalizeLibrarySearchText(name).contains(word),
      )) {
    return true;
  }

  final isbnQuery = _tryNormalizeIsbn(word);
  for (final isbn in item.isbns) {
    final normalizedStoredIsbn = _tryNormalizeIsbn(isbn);
    if (normalizedStoredIsbn != null &&
        (normalizedStoredIsbn.contains(isbnQuery ?? word) ||
            (isbnQuery != null && isbn.contains(word)))) {
      return true;
    }
  }
  return false;
}

String? _tryNormalizeIsbn(String value) {
  try {
    return normalizeIsbn(value);
  } on InvalidIsbnException {
    return null;
  }
}

String normalizeLibrarySearchText(String value) {
  var normalized = value.toLowerCase();
  const replacements = {
    'à': 'a',
    'á': 'a',
    'â': 'a',
    'ã': 'a',
    'ä': 'a',
    'å': 'a',
    'ç': 'c',
    'è': 'e',
    'é': 'e',
    'ê': 'e',
    'ë': 'e',
    'ì': 'i',
    'í': 'i',
    'î': 'i',
    'ï': 'i',
    'ñ': 'n',
    'ò': 'o',
    'ó': 'o',
    'ô': 'o',
    'õ': 'o',
    'ö': 'o',
    'ù': 'u',
    'ú': 'u',
    'û': 'u',
    'ü': 'u',
    'ý': 'y',
    'ÿ': 'y',
    'œ': 'oe',
    'æ': 'ae',
  };
  for (final replacement in replacements.entries) {
    normalized = normalized.replaceAll(replacement.key, replacement.value);
  }
  return normalized;
}

int _compareItems(LibraryItem left, LibraryItem right, LibrarySort sort) {
  var primaryOrder = 0;
  switch (sort) {
    case LibrarySort.titleAscending:
      primaryOrder = _compareTitles(left, right);
    case LibrarySort.titleDescending:
      primaryOrder = -_compareTitleText(left, right);
    case LibrarySort.recentlyAdded:
      primaryOrder = right.createdAt.compareTo(left.createdAt);
    case LibrarySort.highestRated:
      primaryOrder = _compareNullableDescending(
        left.displayedRatingHalfStars,
        right.displayedRatingHalfStars,
      );
    case LibrarySort.recentlyRead:
      primaryOrder = _compareNullableDatesDescending(
        left.lastReadAt,
        right.lastReadAt,
      );
  }
  if (primaryOrder != 0) {
    return primaryOrder;
  }
  return _compareTitles(left, right);
}

int _compareTitles(LibraryItem left, LibraryItem right) {
  final titleOrder = _compareTitleText(left, right);
  return titleOrder != 0 ? titleOrder : left.work.id.compareTo(right.work.id);
}

int _compareTitleText(LibraryItem left, LibraryItem right) {
  final normalizedOrder = normalizeLibrarySearchText(left.work.title)
      .compareTo(normalizeLibrarySearchText(right.work.title));
  if (normalizedOrder != 0) {
    return normalizedOrder;
  }
  return left.work.title.compareTo(right.work.title);
}

int _compareNullableDescending<T extends Comparable<T>>(T? left, T? right) {
  if (left == null || right == null) {
    if (left == null && right == null) {
      return 0;
    }
    return left == null ? 1 : -1;
  }
  return right.compareTo(left);
}

int _compareNullableDatesDescending(DateTime? left, DateTime? right) =>
    _compareNullableDescending(left, right);
