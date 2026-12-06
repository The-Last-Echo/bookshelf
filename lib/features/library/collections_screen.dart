import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/collection_error_messages.dart';
import '../../core/providers.dart';
import '../../core/strings.dart';
import '../../domain/models/collection.dart';
import '../../domain/models/library_query.dart';
import 'library_screen.dart';

class CollectionsScreen extends ConsumerWidget {
  const CollectionsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final collections = ref.watch(watchCollectionsProvider);
    return Scaffold(
      appBar: AppBar(title: const Text(Strings.collections)),
      body: collections.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (error, stackTrace) =>
            Center(child: Text(Strings.collectionsLoadingFailed)),
        data: (summaries) => summaries.isEmpty
            ? Center(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const Text(Strings.noCollections),
                    const SizedBox(height: 12),
                    FilledButton.icon(
                      onPressed: () => _createCollection(context, ref),
                      icon: const Icon(Icons.add),
                      label: const Text(Strings.createCollection),
                    ),
                  ],
                ),
              )
            : ListView.separated(
                itemCount: summaries.length,
                separatorBuilder: (context, index) => const Divider(height: 1),
                itemBuilder: (context, index) {
                  final summary = summaries[index];
                  return ListTile(
                    key: ValueKey('collection-${summary.collection.id}'),
                    title: Text(summary.collection.name),
                    subtitle: Text(Strings.libraryBookCount(summary.workCount)),
                    onTap: () => context.push(
                      '/library/collections/${summary.collection.id}',
                    ),
                    trailing: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        IconButton(
                          tooltip: Strings.renameCollection,
                          onPressed: () => _renameCollection(
                            context,
                            ref,
                            summary.collection,
                          ),
                          icon: const Icon(Icons.edit_outlined),
                        ),
                        IconButton(
                          tooltip: Strings.deleteCollection,
                          onPressed: () => _deleteCollection(
                            context,
                            ref,
                            summary.collection,
                          ),
                          icon: const Icon(Icons.delete_outline),
                        ),
                      ],
                    ),
                  );
                },
              ),
      ),
      floatingActionButton: FloatingActionButton(
        tooltip: Strings.createCollection,
        onPressed: () => _createCollection(context, ref),
        child: const Icon(Icons.add),
      ),
    );
  }
}

class CollectionDetailScreen extends ConsumerWidget {
  const CollectionDetailScreen({required this.collectionId, super.key});

  final String collectionId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final collections = ref.watch(watchCollectionsProvider);
    final items = ref.watch(watchLibraryItemsProvider);
    final query = ref.watch(libraryQueryProvider);
    return Scaffold(
      appBar: AppBar(
        title: Text(
          collections.asData?.value
                  .where((summary) => summary.collection.id == collectionId)
                  .firstOrNull
                  ?.collection
                  .name ??
              Strings.collections,
        ),
      ),
      body: collections.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (error, stackTrace) =>
            const Center(child: Text(Strings.collectionsLoadingFailed)),
        data: (summaries) {
          final summary = summaries
              .where((item) => item.collection.id == collectionId)
              .firstOrNull;
          if (summary == null) {
            return const Center(child: Text(Strings.collectionNotFound));
          }
          return items.when(
            loading: () => const Center(child: CircularProgressIndicator()),
            error: (error, stackTrace) =>
                const Center(child: Text(Strings.loadingFailed)),
            data: (libraryItems) {
              final works = libraryItems
                  .where(
                    (item) => item.collections.any(
                      (collection) => collection.id == collectionId,
                    ),
                  )
                  .toList();
              if (works.isEmpty) {
                return const Center(child: Text(Strings.emptyCollection));
              }
              final visibleWorks = filterAndSortLibraryItems(works, query);
              return Column(
                children: [
                  Padding(
                    padding: const EdgeInsets.fromLTRB(16, 8, 16, 4),
                    child: TextFormField(
                      key: ValueKey('collection-search-$collectionId'),
                      initialValue: query.text,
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
                  LibraryQueryControls(items: works),
                  Expanded(
                    child: visibleWorks.isEmpty
                        ? Center(
                            child: Column(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                const Text(Strings.noLibraryResults),
                                const SizedBox(height: 12),
                                OutlinedButton(
                                  onPressed: () => ref
                                      .read(libraryQueryProvider.notifier)
                                      .reset(),
                                  child: const Text(Strings.resetFilters),
                                ),
                              ],
                            ),
                          )
                        : LibraryItemList(items: visibleWorks),
                  ),
                ],
              );
            },
          );
        },
      ),
    );
  }
}

Future<void> _createCollection(BuildContext context, WidgetRef ref) async {
  final name = await _askCollectionName(context, Strings.createCollection);
  if (name == null || !context.mounted) {
    return;
  }
  try {
    await ref.read(collectionRepositoryProvider).createCollection(name);
  } on Object catch (error) {
    if (context.mounted) {
      _showCollectionError(context, error);
    }
  }
}

Future<void> _renameCollection(
  BuildContext context,
  WidgetRef ref,
  Collection collection,
) async {
  final name = await _askCollectionName(
    context,
    Strings.renameCollection,
    initialName: collection.name,
  );
  if (name == null || !context.mounted) {
    return;
  }
  try {
    await ref
        .read(collectionRepositoryProvider)
        .renameCollection(collection.id, name);
  } on Object catch (error) {
    if (context.mounted) {
      _showCollectionError(context, error);
    }
  }
}

Future<void> _deleteCollection(
  BuildContext context,
  WidgetRef ref,
  Collection collection,
) async {
  final confirmed = await showDialog<bool>(
    context: context,
    builder: (context) => AlertDialog(
      title: const Text(Strings.deleteCollection),
      content: const Text(Strings.confirmDeleteCollection),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context, false),
          child: const Text(Strings.cancel),
        ),
        FilledButton(
          onPressed: () => Navigator.pop(context, true),
          child: const Text(Strings.deleteCollection),
        ),
      ],
    ),
  );
  if (confirmed != true || !context.mounted) {
    return;
  }
  final repository = ref.read(collectionRepositoryProvider);
  final messenger = ScaffoldMessenger.of(context);
  try {
    await repository.deleteCollection(collection.id);
    if (!context.mounted) {
      return;
    }
    messenger.showSnackBar(
      SnackBar(
        content: const Text(Strings.collectionDeleted),
        duration: const Duration(seconds: 6),
        action: SnackBarAction(
          label: Strings.cancel,
          onPressed: () async {
            try {
              await repository.restoreCollection(collection.id);
            } on Object catch (error) {
              messenger.showSnackBar(
                SnackBar(content: Text(collectionErrorMessage(error))),
              );
            }
          },
        ),
      ),
    );
  } on Object catch (error) {
    _showCollectionError(context, error);
  }
}

Future<String?> _askCollectionName(
  BuildContext context,
  String title, {
  String initialName = '',
}) {
  return showDialog<String>(
    context: context,
    builder: (context) =>
        _CollectionNameDialog(title: title, initialName: initialName),
  );
}

void _showCollectionError(BuildContext context, Object error) {
  ScaffoldMessenger.of(context)
      .showSnackBar(SnackBar(content: Text(collectionErrorMessage(error))));
}

class _CollectionNameDialog extends StatefulWidget {
  const _CollectionNameDialog({required this.title, required this.initialName});

  final String title;
  final String initialName;

  @override
  State<_CollectionNameDialog> createState() => _CollectionNameDialogState();
}

class _CollectionNameDialogState extends State<_CollectionNameDialog> {
  late final _controller = TextEditingController(text: widget.initialName);

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
    title: Text(widget.title),
    content: TextField(
      key: const ValueKey('collection-name-field'),
      controller: _controller,
      autofocus: true,
      maxLength: 60,
      decoration: const InputDecoration(labelText: Strings.collectionName),
      onSubmitted: (value) => Navigator.pop(context, value),
    ),
    actions: [
      TextButton(
        onPressed: () => Navigator.pop(context),
        child: const Text(Strings.cancel),
      ),
      FilledButton(
        key: const ValueKey('collection-name-save'),
        onPressed: () => Navigator.pop(context, _controller.text),
        child: const Text(Strings.saveCollection),
      ),
    ],
  );
}
