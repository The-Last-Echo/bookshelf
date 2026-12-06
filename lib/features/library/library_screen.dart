import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/providers.dart';
import '../../core/strings.dart';
import '../../domain/models/work.dart';

class LibraryScreen extends ConsumerStatefulWidget {
  const LibraryScreen({super.key});

  @override
  ConsumerState<LibraryScreen> createState() => _LibraryScreenState();
}

class _LibraryScreenState extends ConsumerState<LibraryScreen> {
  String _query = '';

  @override
  Widget build(BuildContext context) {
    final workList = _query.isEmpty
        ? ref.watch(watchWorksProvider)
        : ref.watch(searchWorksProvider(_query));

    return Scaffold(
      appBar: AppBar(
        title: const Text(Strings.library),
        bottom: PreferredSize(
          preferredSize: const Size.fromHeight(72),
          child: Padding(
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
            child: TextField(
              key: const ValueKey('library-search'),
              decoration: const InputDecoration(
                hintText: Strings.searchBooks,
                prefixIcon: Icon(Icons.search),
                border: OutlineInputBorder(),
              ),
              onChanged: (value) => setState(() => _query = value.trim()),
            ),
          ),
        ),
      ),
      body: workList.when(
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
        data: (works) => works.isEmpty
            ? _EmptyLibrary(
                message: _query.isEmpty
                    ? Strings.emptyLibrary
                    : Strings.noSearchResults,
                onAddBook: () => context.push('/library/add'),
              )
            : _WorkList(works: works),
      ),
      floatingActionButton: FloatingActionButton(
        tooltip: Strings.addBook,
        onPressed: () => context.push('/library/add'),
        child: const Icon(Icons.add),
      ),
    );
  }
}

class _EmptyLibrary extends StatelessWidget {
  const _EmptyLibrary({required this.message, required this.onAddBook});

  final String message;
  final VoidCallback onAddBook;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(32),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(message, textAlign: TextAlign.center),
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

class _WorkList extends StatelessWidget {
  const _WorkList({required this.works});

  final List<Work> works;

  @override
  Widget build(BuildContext context) {
    return ListView.separated(
      itemCount: works.length,
      separatorBuilder: (context, index) => const Divider(height: 1),
      itemBuilder: (context, index) {
        final work = works[index];
        final authors = work.authors.map((author) => author.name).join(', ');
        return ListTile(
          leading: const Icon(Icons.book_outlined),
          title: Text(work.title),
          subtitle: authors.isEmpty ? null : Text(authors),
          onTap: () => context.push('/library/${work.id}'),
        );
      },
    );
  }
}
