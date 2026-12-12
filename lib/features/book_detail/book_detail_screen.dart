import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/providers.dart';
import '../../core/loan_error_messages.dart';
import '../../core/collection_error_messages.dart';
import '../../core/technical_error_dialog.dart';
import '../../core/strings.dart';
import '../../core/work_error_messages.dart';
import '../../domain/models/copy.dart';
import '../../domain/models/collection.dart';
import '../../domain/models/edition.dart';
import '../../domain/models/loan.dart';
import '../../domain/models/loan_rules.dart';
import '../../domain/models/reading.dart';
import '../../domain/models/work_detail.dart';
import '../../domain/price.dart';
import '../../domain/repositories/loan_errors.dart';
import '../../domain/repositories/work_errors.dart';
import '../loans/loan_date_picker_tile.dart';
import '../loans/person_name_field.dart';
import 'loan_widgets.dart';
import '../reading/reading_section.dart';

class BookDetailScreen extends ConsumerWidget {
  const BookDetailScreen({required this.workId, super.key});

  final String workId;

  Future<void> _deleteBook(BuildContext context, WidgetRef ref) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text(Strings.deleteBook),
        content: const Text(Strings.confirmDeleteBook),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text(Strings.cancel),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text(Strings.deleteBook),
          ),
        ],
      ),
    );
    if (confirmed != true || !context.mounted) {
      return;
    }

    final messenger = ScaffoldMessenger.of(context);
    final repository = ref.read(workRepositoryProvider);
    try {
      await repository.softDeleteWork(workId);
      if (!context.mounted) {
        return;
      }
      context.go('/library');
      messenger.showSnackBar(
        SnackBar(
          content: const Text(Strings.bookDeleted),
          duration: const Duration(seconds: 6),
          persist: false,
          action: SnackBarAction(
            label: Strings.cancel,
            onPressed: () async {
              try {
                await repository.restoreWork(workId);
              } on Object catch (error) {
                messenger.showSnackBar(
                  SnackBar(content: Text('${Strings.restoreFailed} $error')),
                );
              }
            },
          ),
        ),
      );
    } on Object catch (error) {
      if (context.mounted) {
        messenger.showSnackBar(
          SnackBar(content: Text('${Strings.deleteFailed} $error')),
        );
      }
    }
  }

  Future<void> _addCopy(
    BuildContext context,
    WidgetRef ref,
    String editionId,
  ) async {
    final draft = await showDialog<CopyDraft>(
      context: context,
      builder: (context) => const _AddCopyDialog(),
    );
    if (draft == null || !context.mounted) {
      return;
    }
    try {
      await ref.read(workRepositoryProvider).addCopy(editionId, draft);
      ref.invalidate(previousPersonNamesProvider);
    } on Object catch (error) {
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              error is LoanRepositoryException
                  ? loanErrorMessage(error)
                  : '${Strings.addFailed} $error',
            ),
          ),
        );
      }
    }
  }

  Future<void> _editCopy(BuildContext context, WidgetRef ref, Copy copy) async {
    final draft = await showDialog<CopyDraft>(
      context: context,
      builder: (context) => _AddCopyDialog(existingCopy: copy),
    );
    if (draft == null || !context.mounted) {
      return;
    }
    try {
      await ref
          .read(workRepositoryProvider)
          .updateCopy(
            copy.id,
            CopyDetailsDraft(
              purchaseDate: copy.ownership == 'owned'
                  ? draft.purchaseDate
                  : copy.purchaseDate,
              purchasePriceCents: copy.ownership == 'owned'
                  ? draft.purchasePriceCents
                  : copy.purchasePriceCents,
              purchasePlace: copy.ownership == 'owned'
                  ? draft.purchasePlace
                  : copy.purchasePlace,
              condition: draft.condition,
            ),
          );
    } on WorkRepositoryException catch (error) {
      if (context.mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text(workErrorMessage(error))));
      }
    } on Object catch (error) {
      if (context.mounted) {
        await showTechnicalErrorDialog(
          context,
          message: Strings.editionCopyOperationFailed,
          error: error,
        );
      }
    }
  }

  Future<void> _deleteCopy(
    BuildContext context,
    WidgetRef ref,
    Copy copy,
  ) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text(Strings.deleteCopy),
        content: const Text(Strings.confirmDeleteCopy),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text(Strings.cancel),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text(Strings.remove),
          ),
        ],
      ),
    );
    if (confirmed != true || !context.mounted) {
      return;
    }
    final messenger = ScaffoldMessenger.of(context);
    final repository = ref.read(workRepositoryProvider);
    try {
      await repository.softDeleteCopy(copy.id);
      if (!context.mounted) {
        return;
      }
      messenger.showSnackBar(
        SnackBar(
          content: const Text(Strings.copyDeleted),
          duration: const Duration(seconds: 6),
          persist: false,
          action: SnackBarAction(
            label: Strings.cancel,
            onPressed: () async {
              try {
                await repository.restoreCopy(copy.id);
                messenger.showSnackBar(
                  const SnackBar(content: Text(Strings.copyRestored)),
                );
              } on WorkRepositoryException catch (error) {
                messenger.showSnackBar(
                  SnackBar(content: Text(workErrorMessage(error))),
                );
              } on Object catch (error) {
                if (context.mounted) {
                  await showTechnicalErrorDialog(
                    context,
                    message: Strings.editionCopyOperationFailed,
                    error: error,
                  );
                }
              }
            },
          ),
        ),
      );
    } on WorkRepositoryException catch (error) {
      messenger.showSnackBar(SnackBar(content: Text(workErrorMessage(error))));
    } on Object catch (error) {
      if (context.mounted) {
        await showTechnicalErrorDialog(
          context,
          message: Strings.editionCopyOperationFailed,
          error: error,
        );
      }
    }
  }

  Future<void> _deleteEdition(
    BuildContext context,
    WidgetRef ref,
    EditionDetail editionDetail,
  ) async {
    final copyCount = editionDetail.copies.length;
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text(Strings.deleteEdition),
        content: Text(Strings.confirmDeleteEdition(copyCount)),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text(Strings.cancel),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text(Strings.remove),
          ),
        ],
      ),
    );
    if (confirmed != true || !context.mounted) {
      return;
    }
    final messenger = ScaffoldMessenger.of(context);
    final repository = ref.read(workRepositoryProvider);
    try {
      final deletedCopies = await repository.softDeleteEdition(
        editionDetail.edition.id,
      );
      if (!context.mounted) {
        return;
      }
      messenger.showSnackBar(
        SnackBar(
          content: Text(Strings.editionDeleted(deletedCopies)),
          duration: const Duration(seconds: 6),
          persist: false,
          action: SnackBarAction(
            label: Strings.cancel,
            onPressed: () async {
              try {
                await repository.restoreEdition(editionDetail.edition.id);
                messenger.showSnackBar(
                  const SnackBar(content: Text(Strings.editionRestored)),
                );
              } on WorkRepositoryException catch (error) {
                messenger.showSnackBar(
                  SnackBar(content: Text(workErrorMessage(error))),
                );
              } on Object catch (error) {
                if (context.mounted) {
                  await showTechnicalErrorDialog(
                    context,
                    message: Strings.editionCopyOperationFailed,
                    error: error,
                  );
                }
              }
            },
          ),
        ),
      );
    } on WorkRepositoryException catch (error) {
      messenger.showSnackBar(SnackBar(content: Text(workErrorMessage(error))));
    } on Object catch (error) {
      if (context.mounted) {
        await showTechnicalErrorDialog(
          context,
          message: Strings.editionCopyOperationFailed,
          error: error,
        );
      }
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final detail = ref.watch(watchWorkProvider(workId));
    return Scaffold(
      appBar: AppBar(
        title: const Text(Strings.bookDetail),
        actions: [
          if (detail.asData?.value?.work case final work?)
            _FavoriteButton(workId: work.id, isFavorite: work.isFavorite),
          IconButton(
            tooltip: Strings.edit,
            onPressed: () => context.push('/library/$workId/edit'),
            icon: const Icon(Icons.edit_outlined),
          ),
          IconButton(
            tooltip: Strings.deleteBook,
            onPressed: () => _deleteBook(context, ref),
            icon: const Icon(Icons.delete_outline),
          ),
        ],
      ),
      body: detail.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (error, stackTrace) => Center(
          child: Padding(
            padding: const EdgeInsets.all(24),
            child: Text('${Strings.detailLoadingFailed} $error'),
          ),
        ),
        data: (value) => value == null
            ? const Center(child: Text(Strings.noBookFound))
            : _WorkDetailBody(
                detail: value,
                onAddCopy: (editionId) => _addCopy(context, ref, editionId),
                onEditCopy: (copy) => _editCopy(context, ref, copy),
                onDeleteCopy: (copy) => _deleteCopy(context, ref, copy),
                onEditEdition: (edition) => context.push(
                  '/library/$workId/editions/${edition.id}/edit',
                ),
                onDeleteEdition: (edition) =>
                    _deleteEdition(context, ref, edition),
                onAddEdition: () =>
                    context.push('/library/$workId/add-edition'),
              ),
      ),
    );
  }
}

class _FavoriteButton extends ConsumerStatefulWidget {
  const _FavoriteButton({required this.workId, required this.isFavorite});

  final String workId;
  final bool isFavorite;

  @override
  ConsumerState<_FavoriteButton> createState() => _FavoriteButtonState();
}

class _FavoriteButtonState extends ConsumerState<_FavoriteButton> {
  bool? _optimisticFavorite;
  bool _saving = false;

  bool get _isFavorite => _optimisticFavorite ?? widget.isFavorite;

  @override
  void didUpdateWidget(covariant _FavoriteButton oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (_optimisticFavorite == widget.isFavorite) {
      _optimisticFavorite = null;
    }
  }

  @override
  Widget build(BuildContext context) => IconButton(
    key: const ValueKey('book-favorite-button'),
    tooltip: _isFavorite ? Strings.removeFromFavorites : Strings.addToFavorites,
    onPressed: _saving ? null : _toggleFavorite,
    icon: Icon(_isFavorite ? Icons.favorite : Icons.favorite_border),
  );

  Future<void> _toggleFavorite() async {
    final nextFavorite = !_isFavorite;
    setState(() {
      _optimisticFavorite = nextFavorite;
      _saving = true;
    });
    try {
      await ref
          .read(workRepositoryProvider)
          .setFavorite(widget.workId, nextFavorite);
    } on Object catch (error) {
      if (mounted) {
        setState(() => _optimisticFavorite = null);
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('${Strings.favoriteOperationFailed} $error')),
        );
      }
    } finally {
      if (mounted) {
        setState(() => _saving = false);
      }
    }
  }
}

class _WorkDetailBody extends ConsumerWidget {
  const _WorkDetailBody({
    required this.detail,
    required this.onAddCopy,
    required this.onEditCopy,
    required this.onDeleteCopy,
    required this.onEditEdition,
    required this.onDeleteEdition,
    required this.onAddEdition,
  });

  final WorkDetail detail;
  final ValueChanged<String> onAddCopy;
  final ValueChanged<Copy> onEditCopy;
  final ValueChanged<Copy> onDeleteCopy;
  final ValueChanged<Edition> onEditEdition;
  final ValueChanged<EditionDetail> onDeleteEdition;
  final VoidCallback onAddEdition;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final work = detail.work;
    final readings = ref.watch(watchReadingsProvider(work.id)).asData?.value;
    final loansValue = ref.watch(watchLoansForWorkProvider(work.id));
    final collectionValue = ref.watch(watchCollectionsForWorkProvider(work.id));
    final loans = loansValue.asData?.value;
    final today = ref.watch(clockProvider)().toLocal();
    final displayedRating = readings == null
        ? null
        : displayedRatingForWork(readings.map((item) => item.reading));
    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        Text(work.title, style: Theme.of(context).textTheme.headlineSmall),
        if (displayedRating != null)
          Text(
            Strings.ratingLabel(displayedRating),
            style: Theme.of(context).textTheme.bodyMedium,
          ),
        ReadingSection(workId: work.id),
        if (work.authors.isNotEmpty) ...[
          const SizedBox(height: 12),
          Text(Strings.authors, style: Theme.of(context).textTheme.titleMedium),
          for (final author in work.authors) Text('• ${author.name}'),
        ],
        if (work.genres.isNotEmpty) ...[
          const SizedBox(height: 8),
          Text(Strings.genres, style: Theme.of(context).textTheme.titleMedium),
          for (final genre in work.genres) Text('• ${genre.name}'),
        ],
        if (work.summary != null && work.summary!.trim().isNotEmpty) ...[
          const SizedBox(height: 16),
          Text(Strings.summary, style: Theme.of(context).textTheme.titleMedium),
          Text(work.summary!),
        ],
        const SizedBox(height: 24),
        for (final editionDetail in detail.editions)
          _EditionCard(
            detail: editionDetail,
            loans: loans,
            today: today,
            onAddCopy: () => onAddCopy(editionDetail.edition.id),
            onEditCopy: onEditCopy,
            onDeleteCopy: onDeleteCopy,
            onEditEdition: () => onEditEdition(editionDetail.edition),
            onDeleteEdition: () => onDeleteEdition(editionDetail),
          ),
        if (loansValue.hasError)
          Text(
            Strings.loanOperationFailed,
            style: TextStyle(color: Theme.of(context).colorScheme.error),
          ),
        if (loans != null) LoanHistorySection(loans: loans, today: today),
        const SizedBox(height: 8),
        OutlinedButton.icon(
          onPressed: onAddEdition,
          icon: const Icon(Icons.add),
          label: const Text(Strings.addEdition),
        ),
        const SizedBox(height: 8),
        if (collectionValue.asData?.value case final collections?
            when collections.isNotEmpty) ...[
          Text(
            Strings.collections,
            style: Theme.of(context).textTheme.titleMedium,
          ),
          Wrap(
            spacing: 8,
            children: [
              for (final collection in collections)
                Chip(label: Text(collection.name)),
            ],
          ),
        ],
        OutlinedButton.icon(
          key: const ValueKey('book-add-to-collection'),
          onPressed: () => _editWorkCollections(
            context,
            ref,
            work.id,
            (collectionValue.asData?.value ?? const <Collection>[])
                .map((collection) => collection.id)
                .toSet(),
          ),
          icon: const Icon(Icons.collections_bookmark_outlined),
          label: const Text(Strings.addToCollection),
        ),
      ],
    );
  }
}

Future<void> _editWorkCollections(
  BuildContext context,
  WidgetRef ref,
  String workId,
  Set<String> initialIds,
) async {
  final selection = await showDialog<Set<String>>(
    context: context,
    builder: (context) =>
        _CollectionSelectionDialog(workId: workId, selectedIds: initialIds),
  );
  if (selection == null || !context.mounted) {
    return;
  }
  try {
    await ref
        .read(collectionRepositoryProvider)
        .setWorkCollections(workId, selection);
  } on Object catch (error) {
    if (context.mounted) {
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text(collectionErrorMessage(error))));
    }
  }
}

class _CollectionSelectionDialog extends ConsumerStatefulWidget {
  const _CollectionSelectionDialog({
    required this.workId,
    required this.selectedIds,
  });

  final String workId;
  final Set<String> selectedIds;

  @override
  ConsumerState<_CollectionSelectionDialog> createState() =>
      _CollectionSelectionDialogState();
}

class _CollectionSelectionDialogState
    extends ConsumerState<_CollectionSelectionDialog> {
  late final Set<String> _selectedIds = {...widget.selectedIds};
  String? _errorMessage;
  bool _creating = false;

  Future<void> _createCollection() async {
    final name = await showDialog<String>(
      context: context,
      builder: (context) => const _NewCollectionNameDialog(),
    );
    if (name == null || !mounted) {
      return;
    }
    setState(() {
      _creating = true;
      _errorMessage = null;
    });
    try {
      final collection = await ref
          .read(collectionRepositoryProvider)
          .createCollection(name);
      if (mounted) {
        setState(() {
          _selectedIds.add(collection.id);
          _creating = false;
        });
      }
    } on Object catch (error) {
      if (mounted) {
        setState(() {
          _errorMessage = collectionErrorMessage(error);
          _creating = false;
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final collections = ref.watch(watchCollectionsProvider);
    return AlertDialog(
      title: const Text(Strings.addToCollection),
      content: SizedBox(
        width: double.maxFinite,
        child: collections.when(
          loading: () => const Center(child: CircularProgressIndicator()),
          error: (error, stackTrace) =>
              const Text(Strings.collectionsLoadingFailed),
          data: (summaries) => SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                if (summaries.isEmpty)
                  const Text(Strings.noCollectionsAvailable),
                for (final summary in summaries)
                  CheckboxListTile(
                    contentPadding: EdgeInsets.zero,
                    title: Text(summary.collection.name),
                    value: _selectedIds.contains(summary.collection.id),
                    onChanged: (selected) => setState(() {
                      if (selected == true) {
                        _selectedIds.add(summary.collection.id);
                      } else {
                        _selectedIds.remove(summary.collection.id);
                      }
                    }),
                  ),
                TextButton.icon(
                  key: const ValueKey('collection-create-from-work'),
                  onPressed: _creating ? null : _createCollection,
                  icon: const Icon(Icons.add),
                  label: const Text(Strings.createNewCollection),
                ),
                if (_errorMessage case final message?)
                  Text(
                    message,
                    style: TextStyle(
                      color: Theme.of(context).colorScheme.error,
                    ),
                  ),
              ],
            ),
          ),
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: const Text(Strings.cancel),
        ),
        FilledButton(
          key: const ValueKey('collection-selection-save'),
          onPressed: collections.hasValue
              ? () => Navigator.pop(context, Set<String>.of(_selectedIds))
              : null,
          child: const Text(Strings.apply),
        ),
      ],
    );
  }
}

class _NewCollectionNameDialog extends StatefulWidget {
  const _NewCollectionNameDialog();

  @override
  State<_NewCollectionNameDialog> createState() =>
      _NewCollectionNameDialogState();
}

class _NewCollectionNameDialogState extends State<_NewCollectionNameDialog> {
  final _controller = TextEditingController();

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
    title: const Text(Strings.createNewCollection),
    content: TextField(
      key: const ValueKey('collection-new-name-field'),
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
        onPressed: () => Navigator.pop(context, _controller.text),
        child: const Text(Strings.createCollection),
      ),
    ],
  );
}

class _EditionCard extends StatelessWidget {
  const _EditionCard({
    required this.detail,
    required this.loans,
    required this.today,
    required this.onAddCopy,
    required this.onEditCopy,
    required this.onDeleteCopy,
    required this.onEditEdition,
    required this.onDeleteEdition,
  });

  final EditionDetail detail;
  final List<Loan>? loans;
  final DateTime today;
  final VoidCallback onAddCopy;
  final ValueChanged<Copy> onEditCopy;
  final ValueChanged<Copy> onDeleteCopy;
  final VoidCallback onEditEdition;
  final VoidCallback onDeleteEdition;

  @override
  Widget build(BuildContext context) {
    final edition = detail.edition;
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              Strings.edition,
              style: Theme.of(context).textTheme.titleLarge,
            ),
            const SizedBox(height: 8),
            _OptionalValue(Strings.isbnLabel, edition.isbn),
            _OptionalValue(Strings.publisher, edition.publisher),
            _OptionalValue(
              Strings.pageCountLabel,
              edition.pageCount?.toString(),
            ),
            _OptionalValue(Strings.language, edition.language),
            const SizedBox(height: 12),
            Align(
              alignment: Alignment.centerRight,
              child: Row(
                mainAxisAlignment: MainAxisAlignment.end,
                children: [
                  TextButton.icon(
                    onPressed: onAddCopy,
                    icon: const Icon(Icons.add),
                    label: const Text(Strings.addCopy),
                  ),
                  PopupMenuButton<_EditionCopyAction>(
                    key: ValueKey('edition-actions-${edition.id}'),
                    tooltip: Strings.edit,
                    onSelected: (action) {
                      switch (action) {
                        case _EditionCopyAction.edit:
                          onEditEdition();
                        case _EditionCopyAction.delete:
                          onDeleteEdition();
                      }
                    },
                    itemBuilder: (context) => [
                      const PopupMenuItem(
                        value: _EditionCopyAction.edit,
                        child: Text(Strings.edit),
                      ),
                      const PopupMenuItem(
                        value: _EditionCopyAction.delete,
                        child: Text(Strings.remove),
                      ),
                    ],
                  ),
                ],
              ),
            ),
            for (var index = 0; index < detail.copies.length; index++) ...[
              if (index > 0) const Divider(),
              LoanCopyDetails(
                copy: detail.copies[index],
                copyNumber: index + 1,
                loans: loans,
                today: today,
                onEditCopy: onEditCopy,
                onDeleteCopy: onDeleteCopy,
              ),
            ],
          ],
        ),
      ),
    );
  }
}

class _OptionalValue extends StatelessWidget {
  const _OptionalValue(this.label, this.value);

  final String label;
  final String? value;

  @override
  Widget build(BuildContext context) {
    if (value == null || value!.trim().isEmpty) {
      return const SizedBox.shrink();
    }
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 2),
      child: Text('$label : ${value!.trim()}'),
    );
  }
}

String _dateLabel(DateTime date) {
  return Strings.formatDate(date);
}

class _AddCopyDialog extends ConsumerStatefulWidget {
  const _AddCopyDialog({this.existingCopy});

  final Copy? existingCopy;

  @override
  ConsumerState<_AddCopyDialog> createState() => _AddCopyDialogState();
}

class _AddCopyDialogState extends ConsumerState<_AddCopyDialog> {
  final _formKey = GlobalKey<FormState>();
  final _priceController = TextEditingController();
  final _placeController = TextEditingController();
  final _conditionController = TextEditingController();
  final _personNameController = TextEditingController();
  late String _ownership;
  DateTime? _purchaseDate;
  late DateTime _startedOn = calendarDate(ref.read(clockProvider)().toLocal());
  DateTime? _dueOn;
  bool _dateErrorsVisible = false;

  @override
  void initState() {
    super.initState();
    final copy = widget.existingCopy;
    _ownership = copy?.ownership ?? 'owned';
    _purchaseDate = copy?.purchaseDate;
    _placeController.text = copy?.purchasePlace ?? '';
    _conditionController.text = copy?.condition ?? '';
    if (copy?.purchasePriceCents case final cents?) {
      _priceController.text =
          '${cents ~/ 100},${(cents % 100).toString().padLeft(2, '0')}';
    }
  }

  @override
  void dispose() {
    _priceController.dispose();
    _placeController.dispose();
    _conditionController.dispose();
    _personNameController.dispose();
    super.dispose();
  }

  String? _validatePrice(String? value) {
    if (value == null || value.trim().isEmpty) {
      return null;
    }
    try {
      parsePriceToCents(value);
      return null;
    } on InvalidPriceException catch (error) {
      return error.kind == PriceErrorKind.negative
          ? Strings.negativePrice
          : Strings.invalidPrice;
    }
  }

  Future<void> _selectDate() async {
    final today = localLoanDate(
      calendarDate(ref.read(clockProvider)().toLocal()),
    );
    final date = await showDatePicker(
      context: context,
      initialDate: _purchaseDate == null
          ? today
          : localLoanDate(_purchaseDate!),
      firstDate: DateTime(1800),
      lastDate: DateTime(2100),
      helpText: Strings.datePickerHelp,
      cancelText: Strings.cancel,
      confirmText: Strings.confirm,
    );
    if (date != null && mounted) {
      setState(() {
        _purchaseDate = DateTime.utc(date.year, date.month, date.day);
      });
    }
  }

  Future<void> _selectLoanDate({required bool dueDate}) async {
    final initial = dueDate ? (_dueOn ?? _startedOn) : _startedOn;
    final date = await showDatePicker(
      context: context,
      initialDate: localLoanDate(initial),
      firstDate: DateTime(1800),
      lastDate: DateTime(2100),
      helpText: dueDate ? Strings.loanDueDate : Strings.borrowedStartDate,
      cancelText: Strings.cancel,
      confirmText: Strings.confirm,
    );
    if (date != null && mounted) {
      setState(() {
        if (dueDate) {
          _dueOn = calendarDate(date);
        } else {
          _startedOn = calendarDate(date);
        }
      });
    }
  }

  void _save() {
    setState(() => _dateErrorsVisible = true);
    if (!_formKey.currentState!.validate()) {
      return;
    }
    if (widget.existingCopy == null &&
        _ownership == 'borrowed' &&
        (_startedOn.isAfter(
              calendarDate(ref.read(clockProvider)().toLocal()),
            ) ||
            (_dueOn != null && _dueOn!.isBefore(_startedOn)))) {
      return;
    }
    final price = _priceController.text.trim();
    Navigator.pop(
      context,
      CopyDraft(
        ownership: _ownership,
        borrowDraft: widget.existingCopy == null && _ownership == 'borrowed'
            ? BorrowDraft(
                personName: _personNameController.text,
                startedOn: _startedOn,
                dueOn: _dueOn,
              )
            : null,
        purchaseDate: _ownership == 'owned' ? _purchaseDate : null,
        purchasePriceCents: _ownership == 'owned' && price.isNotEmpty
            ? parsePriceToCents(price)
            : null,
        purchasePlace: _ownership == 'owned' ? _placeController.text : null,
        condition: _conditionController.text,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final today = calendarDate(ref.watch(clockProvider)().toLocal());
    return AlertDialog(
      key: const ValueKey('add-copy-dialog'),
      title: Text(
        widget.existingCopy == null ? Strings.addCopy : Strings.editCopyTitle,
      ),
      content: Form(
        key: _formKey,
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              if (widget.existingCopy == null)
                DropdownButtonFormField<String>(
                  key: const ValueKey('copy-origin'),
                  initialValue: _ownership,
                  decoration: const InputDecoration(
                    labelText: Strings.copyOrigin,
                  ),
                  items: const [
                    DropdownMenuItem(
                      value: 'owned',
                      child: Text(Strings.ownedOrigin),
                    ),
                    DropdownMenuItem(
                      value: 'borrowed',
                      child: Text(Strings.borrowedOrigin),
                    ),
                  ],
                  onChanged: (value) => setState(() => _ownership = value!),
                ),
              if (widget.existingCopy == null && _ownership == 'borrowed') ...[
                PersonNameField(
                  fieldKey: const ValueKey('borrow-person-name'),
                  label: Strings.borrowedFromLabel,
                  onChanged: (value) => _personNameController.text = value,
                  validator: (value) => value == null || value.trim().isEmpty
                      ? Strings.loanPersonRequired
                      : null,
                ),
                LoanDatePickerTile(
                  key: const ValueKey('borrow-start-date'),
                  label: Strings.borrowedStartDate,
                  date: _startedOn,
                  onTap: () => _selectLoanDate(dueDate: false),
                  errorMessage: _dateErrorsVisible && _startedOn.isAfter(today)
                      ? Strings.loanStartDateInFuture
                      : null,
                ),
                LoanDatePickerTile(
                  key: const ValueKey('borrow-due-date'),
                  label: Strings.loanDueDate,
                  date: _dueOn,
                  emptyLabel: Strings.noLoanDueDate,
                  onTap: () => _selectLoanDate(dueDate: true),
                  onClear: _dueOn == null
                      ? null
                      : () => setState(() => _dueOn = null),
                  errorMessage:
                      _dateErrorsVisible &&
                          _dueOn != null &&
                          _dueOn!.isBefore(_startedOn)
                      ? Strings.loanDueDateBeforeStart
                      : null,
                ),
              ],
              TextFormField(
                key: const ValueKey('copy-condition'),
                controller: _conditionController,
                decoration: const InputDecoration(
                  labelText: Strings.copyCondition,
                ),
              ),
              if (_ownership == 'owned') ...[
                ListTile(
                  contentPadding: EdgeInsets.zero,
                  title: const Text(Strings.purchaseDate),
                  subtitle: Text(
                    _purchaseDate == null
                        ? Strings.choosePurchaseDate
                        : _dateLabel(_purchaseDate!),
                  ),
                  trailing: _purchaseDate == null
                      ? null
                      : IconButton(
                          key: const ValueKey('clear-copy-purchase-date'),
                          tooltip: Strings.clearPurchaseDate,
                          onPressed: () => setState(() => _purchaseDate = null),
                          icon: const Icon(Icons.clear),
                        ),
                  onTap: _selectDate,
                ),
                TextFormField(
                  key: const ValueKey('copy-price'),
                  controller: _priceController,
                  decoration: const InputDecoration(labelText: Strings.price),
                  keyboardType: const TextInputType.numberWithOptions(
                    decimal: true,
                  ),
                  validator: _validatePrice,
                ),
                TextFormField(
                  key: const ValueKey('copy-place'),
                  controller: _placeController,
                  decoration: const InputDecoration(
                    labelText: Strings.purchasePlace,
                  ),
                ),
              ],
            ],
          ),
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: const Text(Strings.cancel),
        ),
        FilledButton(
          key: const ValueKey('copy-dialog-save'),
          onPressed: _save,
          child: Text(
            widget.existingCopy == null
                ? Strings.saveBook
                : Strings.saveChanges,
          ),
        ),
      ],
    );
  }
}

enum _EditionCopyAction { edit, delete }
