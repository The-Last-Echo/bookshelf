import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/providers.dart';
import '../../core/strings.dart';
import '../../domain/models/collection.dart';
import '../../domain/models/library_item.dart';
import '../../domain/models/library_query.dart';

class LibraryScreen extends ConsumerStatefulWidget {
  const LibraryScreen({super.key});

  @override
  ConsumerState<LibraryScreen> createState() => _LibraryScreenState();
}

class _LibraryScreenState extends ConsumerState<LibraryScreen> {
  final _searchController = TextEditingController();

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    ref.listen(libraryQueryProvider, (previous, next) {
      final nextText = next.text;
      if (nextText != _searchController.text) {
        _searchController.value = TextEditingValue(
          text: nextText,
          selection: TextSelection.collapsed(offset: nextText.length),
        );
      }
    });

    final query = ref.watch(libraryQueryProvider);
    final libraryItems = ref.watch(watchLibraryItemsProvider);
    final filteredItems = ref.watch(filteredLibraryItemsProvider);
    return Scaffold(
      appBar: AppBar(
        title: const Text(Strings.library),
        actions: [
          IconButton(
            key: const ValueKey('library-collections-button'),
            tooltip: Strings.collections,
            onPressed: () => context.push('/library/collections'),
            icon: const Icon(Icons.collections_bookmark_outlined),
          ),
          IconButton(
            key: const ValueKey('library-statistics-button'),
            tooltip: Strings.statistics,
            onPressed: () => context.push('/library/statistics'),
            icon: const Icon(Icons.bar_chart),
          ),
        ],
        bottom: PreferredSize(
          preferredSize: const Size.fromHeight(72),
          child: Padding(
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
            child: TextField(
              key: const ValueKey('library-search'),
              controller: _searchController,
              decoration: const InputDecoration(
                hintText: Strings.searchBooks,
                prefixIcon: Icon(Icons.search),
                border: OutlineInputBorder(),
              ),
              onChanged: (value) => ref
                  .read(libraryQueryProvider.notifier)
                  .update(query.copyWith(text: value)),
            ),
          ),
        ),
      ),
      body: Column(
        children: [
          LibraryQueryControls(items: libraryItems.asData?.value ?? const []),
          Expanded(
            child: filteredItems.when(
              loading: () => const Center(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    CircularProgressIndicator(),
                    SizedBox(height: 12),
                    Text(Strings.loading),
                  ],
                ),
              ),
              error: (error, stackTrace) => Center(
                child: Padding(
                  padding: const EdgeInsets.all(24),
                  child: Text('${Strings.loadingFailed} $error'),
                ),
              ),
              data: (items) {
                final allItems = libraryItems.asData?.value ?? const [];
                if (allItems.isEmpty) {
                  return _EmptyLibrary(
                    onAddBook: () => context.push('/library/add'),
                  );
                }
                if (items.isEmpty) {
                  return _NoLibraryResults(onReset: _resetQuery);
                }
                return LibraryItemList(items: items);
              },
            ),
          ),
        ],
      ),
      floatingActionButton: FloatingActionButton(
        tooltip: Strings.addBook,
        onPressed: () => context.push('/library/add'),
        child: const Icon(Icons.add),
      ),
    );
  }

  void _resetQuery() {
    _searchController.clear();
    ref.read(libraryQueryProvider.notifier).reset();
  }
}

class LibraryQueryControls extends ConsumerWidget {
  const LibraryQueryControls({required this.items, super.key});

  final List<LibraryItem> items;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final query = ref.watch(libraryQueryProvider);
    final collections = ref.watch(watchCollectionsProvider);
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 4),
          child: Row(
            children: [
              OutlinedButton.icon(
                key: const ValueKey('library-filter-button'),
                onPressed: () => showModalBottomSheet<void>(
                  context: context,
                  isScrollControlled: true,
                  builder: (context) => _LibraryFilterSheet(
                    items: items,
                    collections: collections.asData?.value ?? const [],
                    initialQuery: query,
                    onApply: (next) =>
                        ref.read(libraryQueryProvider.notifier).update(next),
                    onReset: () =>
                        ref.read(libraryQueryProvider.notifier).reset(),
                  ),
                ),
                icon: const Icon(Icons.filter_list),
                label: const Text(Strings.filterLibrary),
              ),
              const SizedBox(width: 8),
              PopupMenuButton<LibrarySort>(
                key: const ValueKey('library-sort-button'),
                tooltip: Strings.sortLibrary,
                initialValue: query.sort,
                onSelected: (sort) => ref
                    .read(libraryQueryProvider.notifier)
                    .update(query.copyWith(sort: sort)),
                itemBuilder: (context) => [
                  for (final sort in LibrarySort.values)
                    PopupMenuItem(value: sort, child: Text(_sortLabel(sort))),
                ],
                child: const Padding(
                  padding: EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(Icons.sort),
                      SizedBox(width: 8),
                      Text(Strings.sortLibrary),
                    ],
                  ),
                ),
              ),
              const Spacer(),
              Text(
                Strings.libraryBookCount(items.length),
                key: const ValueKey('library-book-count'),
              ),
            ],
          ),
        ),
        if (_hasActiveFilters(query))
          _ActiveFilterChips(
            query: query,
            items: items,
            collections: collections.asData?.value ?? const [],
            onChanged: (next) =>
                ref.read(libraryQueryProvider.notifier).update(next),
          ),
      ],
    );
  }
}

class _PossessionBadges extends StatelessWidget {
  const _PossessionBadges({required this.item});

  final LibraryItem item;

  @override
  Widget build(BuildContext context) {
    final badges = <Widget>[];
    if (item.enRetard) {
      badges.add(_PossessionBadge(label: Strings.overdueLoan, prominent: true));
    }
    if (item.lentPersonNames.isNotEmpty && badges.length < 2) {
      badges.add(
        _PossessionBadge(
          label: Strings.lentBadge(
            item.lentPersonNames.first,
            item.nextLentDueOn,
          ),
        ),
      );
    }
    if (item.borrowedPersonNames.isNotEmpty && badges.length < 2) {
      badges.add(
        _PossessionBadge(
          label: Strings.borrowedBadge(
            item.borrowedPersonNames.first,
            item.nextBorrowedDueOn,
          ),
        ),
      );
    }
    if (badges.isEmpty && item.rendu) {
      badges.add(_PossessionBadge(label: Strings.loanReturned, discreet: true));
    }
    if (badges.isEmpty) {
      return const SizedBox.shrink();
    }
    return Padding(
      padding: const EdgeInsets.only(top: 4),
      child: Wrap(spacing: 4, runSpacing: 0, children: badges),
    );
  }
}

class _PossessionBadge extends StatelessWidget {
  const _PossessionBadge({
    required this.label,
    this.prominent = false,
    this.discreet = false,
  });

  final String label;
  final bool prominent;
  final bool discreet;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return Chip(
      visualDensity: VisualDensity.compact,
      labelPadding: const EdgeInsets.symmetric(horizontal: 4),
      backgroundColor: prominent
          ? colors.errorContainer
          : discreet
          ? colors.surfaceContainerHighest
          : colors.secondaryContainer,
      label: Text(
        label,
        style: TextStyle(
          color: prominent
              ? colors.onErrorContainer
              : colors.onSecondaryContainer,
          fontWeight: prominent ? FontWeight.bold : FontWeight.normal,
        ),
      ),
    );
  }
}

class _EmptyLibrary extends StatelessWidget {
  const _EmptyLibrary({required this.onAddBook});

  final VoidCallback onAddBook;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(32),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Text(Strings.emptyLibrary, textAlign: TextAlign.center),
            const SizedBox(height: 16),
            FilledButton.icon(
              onPressed: onAddBook,
              icon: const Icon(Icons.add),
              label: const Text(Strings.addBook),
            ),
          ],
        ),
      ),
    );
  }
}

class _NoLibraryResults extends StatelessWidget {
  const _NoLibraryResults({required this.onReset});

  final VoidCallback onReset;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          const Text(Strings.noLibraryResults),
          const SizedBox(height: 12),
          OutlinedButton(
            key: const ValueKey('library-reset-button'),
            onPressed: onReset,
            child: const Text(Strings.resetFilters),
          ),
        ],
      ),
    );
  }
}

class LibraryItemList extends StatelessWidget {
  const LibraryItemList({required this.items, super.key});

  final List<LibraryItem> items;

  @override
  Widget build(BuildContext context) {
    return ListView.separated(
      itemCount: items.length,
      separatorBuilder: (context, index) => const Divider(height: 1),
      itemBuilder: (context, index) {
        final item = items[index];
        final authorNames = item.authors
            .map((author) => author.name)
            .join(', ');
        final progressPercent = item.progressPercent;
        return ListTile(
          leading: const Icon(Icons.book_outlined),
          title: Text(item.work.title),
          trailing: item.isFavorite
              ? Icon(
                  Icons.favorite,
                  size: 18,
                  color: Theme.of(context).colorScheme.primary,
                  semanticLabel: Strings.favorite,
                )
              : null,
          subtitle: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              if (authorNames.isNotEmpty) Text(authorNames),
              _PossessionBadges(item: item),
              Row(
                children: [
                  Icon(_statusIcon(item.status), size: 16),
                  const SizedBox(width: 4),
                  Text(_statusLabel(item.status)),
                  if (item.displayedRatingHalfStars case final rating?)
                    Padding(
                      padding: const EdgeInsets.only(left: 8),
                      child: _RatingStars(halfStars: rating),
                    ),
                ],
              ),
              if (item.status == LibraryStatus.enCours &&
                  progressPercent != null)
                Padding(
                  padding: const EdgeInsets.only(top: 4),
                  child: ClipRRect(
                    borderRadius: BorderRadius.circular(4),
                    child: LinearProgressIndicator(
                      key: ValueKey('library-progress-${item.work.id}'),
                      value: progressPercent / 100,
                      minHeight: 3,
                    ),
                  ),
                ),
            ],
          ),
          onTap: () => context.push('/library/${item.work.id}'),
        );
      },
    );
  }
}

class _RatingStars extends StatelessWidget {
  const _RatingStars({required this.halfStars});

  final int halfStars;

  @override
  Widget build(BuildContext context) {
    final color = Theme.of(context).colorScheme.primary;
    return Semantics(
      label: Strings.ratingLabel(halfStars),
      child: ExcludeSemantics(
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            for (var index = 0; index < 5; index++)
              Icon(
                halfStars >= (index + 1) * 2
                    ? Icons.star
                    : halfStars == index * 2 + 1
                    ? Icons.star_half
                    : Icons.star_border,
                size: 14,
                color: color,
              ),
          ],
        ),
      ),
    );
  }
}

class _ActiveFilterChips extends StatelessWidget {
  const _ActiveFilterChips({
    required this.query,
    required this.items,
    required this.collections,
    required this.onChanged,
  });

  final LibraryQuery query;
  final List<LibraryItem> items;
  final List<CollectionSummary> collections;
  final ValueChanged<LibraryQuery> onChanged;

  @override
  Widget build(BuildContext context) {
    final genres = {
      for (final item in items)
        for (final genre in item.genres) genre.id: genre.name,
    };
    final collectionNames = {
      for (final summary in collections)
        summary.collection.id: summary.collection.name,
    };
    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      padding: const EdgeInsets.symmetric(horizontal: 12),
      child: Row(
        children: [
          for (final status in query.statuses)
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 4),
              child: InputChip(
                key: ValueKey('active-status-${status.name}'),
                label: Text(_statusLabel(status)),
                onDeleted: () => onChanged(
                  query.copyWith(statuses: {...query.statuses}..remove(status)),
                ),
              ),
            ),
          if (query.favoritesOnly)
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 4),
              child: InputChip(
                key: const ValueKey('active-favorites-only'),
                label: const Text(Strings.favoritesOnly),
                onDeleted: () =>
                    onChanged(query.copyWith(favoritesOnly: false)),
              ),
            ),
          for (final genreId in query.genreIds)
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 4),
              child: InputChip(
                key: ValueKey('active-genre-$genreId'),
                label: Text(genres[genreId] ?? genreId),
                onDeleted: () => onChanged(
                  query.copyWith(
                    genreIds: {...query.genreIds}..remove(genreId),
                  ),
                ),
              ),
            ),
          for (final collectionId in query.collectionIds)
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 4),
              child: InputChip(
                key: ValueKey('active-collection-$collectionId'),
                label: Text(collectionNames[collectionId] ?? collectionId),
                onDeleted: () => onChanged(
                  query.copyWith(
                    collectionIds: {...query.collectionIds}
                      ..remove(collectionId),
                  ),
                ),
              ),
            ),
          for (final flag in query.possessionFlags)
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 4),
              child: InputChip(
                key: ValueKey('active-possession-${flag.name}'),
                label: Text(_possessionLabel(flag)),
                onDeleted: () => onChanged(
                  query.copyWith(
                    possessionFlags: {...query.possessionFlags}..remove(flag),
                  ),
                ),
              ),
            ),
          if (query.minimumRatingHalfStars case final minimum?)
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 4),
              child: InputChip(
                key: const ValueKey('active-minimum-rating'),
                label: Text(
                  '${Strings.minimumRating} : ${Strings.formatRating(minimum)}',
                ),
                onDeleted: () =>
                    onChanged(query.copyWith(clearMinimumRating: true)),
              ),
            ),
        ],
      ),
    );
  }
}

class _LibraryFilterSheet extends StatefulWidget {
  const _LibraryFilterSheet({
    required this.items,
    required this.collections,
    required this.initialQuery,
    required this.onApply,
    required this.onReset,
  });

  final List<LibraryItem> items;
  final List<CollectionSummary> collections;
  final LibraryQuery initialQuery;
  final ValueChanged<LibraryQuery> onApply;
  final VoidCallback onReset;

  @override
  State<_LibraryFilterSheet> createState() => _LibraryFilterSheetState();
}

class _LibraryFilterSheetState extends State<_LibraryFilterSheet> {
  late final Set<LibraryStatus> _statuses = {...widget.initialQuery.statuses};
  late final Set<LibraryPossessionFlag> _possessionFlags = {
    ...widget.initialQuery.possessionFlags,
  };
  late final Set<String> _genreIds = {...widget.initialQuery.genreIds};
  late final Set<String> _collectionIds = {
    ...widget.initialQuery.collectionIds,
  };
  late bool _favoritesOnly = widget.initialQuery.favoritesOnly;
  late int? _minimumRating = widget.initialQuery.minimumRatingHalfStars;

  @override
  Widget build(BuildContext context) {
    final genres = {
      for (final item in widget.items)
        for (final genre in item.genres) genre.id: genre.name,
    };
    return SafeArea(
      child: Padding(
        padding: EdgeInsets.fromLTRB(
          20,
          16,
          20,
          16 + MediaQuery.viewInsetsOf(context).bottom,
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Flexible(
              child: SingleChildScrollView(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      Strings.filterLibrary,
                      style: Theme.of(context).textTheme.titleLarge,
                    ),
                    const SizedBox(height: 16),
                    Text(Strings.allStatuses),
                    Wrap(
                      spacing: 8,
                      children: [
                        for (final status in LibraryStatus.values)
                          FilterChip(
                            key: ValueKey('filter-status-${status.name}'),
                            label: Text(_statusLabel(status)),
                            selected: _statuses.contains(status),
                            onSelected: (selected) => setState(() {
                              if (selected) {
                                _statuses.add(status);
                              } else {
                                _statuses.remove(status);
                              }
                            }),
                          ),
                      ],
                    ),
                    SwitchListTile(
                      key: const ValueKey('filter-favorites-only'),
                      contentPadding: EdgeInsets.zero,
                      title: const Text(Strings.favoritesOnly),
                      value: _favoritesOnly,
                      onChanged: (selected) =>
                          setState(() => _favoritesOnly = selected),
                    ),
                    const SizedBox(height: 8),
                    Text(Strings.possession),
                    Wrap(
                      spacing: 8,
                      children: [
                        for (final flag in LibraryPossessionFlag.values)
                          FilterChip(
                            key: ValueKey('filter-possession-${flag.name}'),
                            label: Text(_possessionLabel(flag)),
                            selected: _possessionFlags.contains(flag),
                            onSelected: (selected) => setState(() {
                              if (selected) {
                                _possessionFlags.add(flag);
                              } else {
                                _possessionFlags.remove(flag);
                              }
                            }),
                          ),
                      ],
                    ),
                    const SizedBox(height: 8),
                    Text(Strings.genres),
                    if (genres.isEmpty)
                      const Text(Strings.noGenresAvailable)
                    else
                      Wrap(
                        spacing: 8,
                        children: [
                          for (final entry in genres.entries)
                            FilterChip(
                              key: ValueKey('filter-genre-${entry.key}'),
                              label: Text(entry.value),
                              selected: _genreIds.contains(entry.key),
                              onSelected: (selected) => setState(() {
                                if (selected) {
                                  _genreIds.add(entry.key);
                                } else {
                                  _genreIds.remove(entry.key);
                                }
                              }),
                            ),
                        ],
                      ),
                    const SizedBox(height: 8),
                    Text(Strings.minimumRating),
                    Wrap(
                      spacing: 8,
                      children: [
                        ChoiceChip(
                          key: const ValueKey('filter-rating-none'),
                          label: const Text(Strings.allRatings),
                          selected: _minimumRating == null,
                          onSelected: (_) =>
                              setState(() => _minimumRating = null),
                        ),
                        for (var rating = 1; rating <= 10; rating++)
                          ChoiceChip(
                            key: ValueKey('filter-rating-$rating'),
                            label: Text(Strings.formatRating(rating)),
                            selected: _minimumRating == rating,
                            onSelected: (_) =>
                                setState(() => _minimumRating = rating),
                          ),
                      ],
                    ),
                    const SizedBox(height: 8),
                    Text(Strings.collections),
                    if (widget.collections.isEmpty)
                      const Text(Strings.noCollectionsAvailable)
                    else
                      Wrap(
                        spacing: 8,
                        children: [
                          for (final summary in widget.collections)
                            FilterChip(
                              key: ValueKey(
                                'filter-collection-${summary.collection.id}',
                              ),
                              label: Text(summary.collection.name),
                              selected: _collectionIds.contains(
                                summary.collection.id,
                              ),
                              onSelected: (selected) => setState(() {
                                if (selected) {
                                  _collectionIds.add(summary.collection.id);
                                } else {
                                  _collectionIds.remove(summary.collection.id);
                                }
                              }),
                            ),
                        ],
                      ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 20),
            Row(
              children: [
                TextButton(
                  key: const ValueKey('library-filter-reset'),
                  onPressed: () {
                    Navigator.of(context).pop();
                    widget.onReset();
                  },
                  child: const Text(Strings.reset),
                ),
                const Spacer(),
                FilledButton(
                  key: const ValueKey('library-filter-apply'),
                  onPressed: () {
                    widget.onApply(
                      LibraryQuery(
                        text: widget.initialQuery.text,
                        statuses: _statuses,
                        possessionFlags: _possessionFlags,
                        genreIds: _genreIds,
                        collectionIds: _collectionIds,
                        favoritesOnly: _favoritesOnly,
                        minimumRatingHalfStars: _minimumRating,
                        sort: widget.initialQuery.sort,
                      ),
                    );
                    Navigator.of(context).pop();
                  },
                  child: const Text(Strings.apply),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

String _statusLabel(LibraryStatus status) => switch (status) {
  LibraryStatus.nonLu => Strings.libraryStatusUnread,
  LibraryStatus.enCours => Strings.libraryStatusInProgress,
  LibraryStatus.lu => Strings.libraryStatusRead,
  LibraryStatus.abandonne => Strings.libraryStatusAbandoned,
};

IconData _statusIcon(LibraryStatus status) => switch (status) {
  LibraryStatus.nonLu => Icons.mark_email_unread_outlined,
  LibraryStatus.enCours => Icons.schedule,
  LibraryStatus.lu => Icons.check_circle_outline,
  LibraryStatus.abandonne => Icons.block,
};

String _sortLabel(LibrarySort sort) => switch (sort) {
  LibrarySort.titleAscending => Strings.sortTitleAscending,
  LibrarySort.titleDescending => Strings.sortTitleDescending,
  LibrarySort.recentlyAdded => Strings.sortRecentlyAdded,
  LibrarySort.highestRated => Strings.sortHighestRated,
  LibrarySort.recentlyRead => Strings.sortRecentlyRead,
};

bool _hasActiveFilters(LibraryQuery query) =>
    query.statuses.isNotEmpty ||
    query.possessionFlags.isNotEmpty ||
    query.genreIds.isNotEmpty ||
    query.collectionIds.isNotEmpty ||
    query.favoritesOnly ||
    query.minimumRatingHalfStars != null;

String _possessionLabel(LibraryPossessionFlag flag) => switch (flag) {
  LibraryPossessionFlag.possede => Strings.filterPossessed,
  LibraryPossessionFlag.pretee => Strings.filterLent,
  LibraryPossessionFlag.empruntee => Strings.filterBorrowed,
  LibraryPossessionFlag.enRetard => Strings.filterOverdue,
  LibraryPossessionFlag.rendu => Strings.filterReturned,
};
