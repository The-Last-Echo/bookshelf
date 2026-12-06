import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/providers.dart';
import '../../core/strings.dart';
import '../../domain/models/copy.dart';
import '../../domain/models/reading.dart';
import '../../domain/models/work_detail.dart';
import '../../domain/price.dart';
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
    } on Object catch (error) {
      if (context.mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text('${Strings.addFailed} $error')));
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
                onAddEdition: () =>
                    context.push('/library/$workId/add-edition'),
              ),
      ),
    );
  }
}

class _WorkDetailBody extends ConsumerWidget {
  const _WorkDetailBody({
    required this.detail,
    required this.onAddCopy,
    required this.onAddEdition,
  });

  final WorkDetail detail;
  final ValueChanged<String> onAddCopy;
  final VoidCallback onAddEdition;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final work = detail.work;
    final readings = ref.watch(watchReadingsProvider(work.id)).asData?.value;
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
            onAddCopy: () => onAddCopy(editionDetail.edition.id),
          ),
        const SizedBox(height: 8),
        OutlinedButton.icon(
          onPressed: onAddEdition,
          icon: const Icon(Icons.add),
          label: const Text(Strings.addEdition),
        ),
      ],
    );
  }
}

class _EditionCard extends StatelessWidget {
  const _EditionCard({required this.detail, required this.onAddCopy});

  final EditionDetail detail;
  final VoidCallback onAddCopy;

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
            for (var index = 0; index < detail.copies.length; index++) ...[
              if (index > 0) const Divider(),
              _CopyDetails(copy: detail.copies[index]),
            ],
            Align(
              alignment: Alignment.centerRight,
              child: TextButton.icon(
                onPressed: onAddCopy,
                icon: const Icon(Icons.add),
                label: const Text(Strings.addCopy),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _CopyDetails extends StatelessWidget {
  const _CopyDetails({required this.copy});

  final Copy copy;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (copy.purchaseDate != null)
          _OptionalValue(Strings.purchasedOn, _dateLabel(copy.purchaseDate!)),
        if (copy.purchasePriceCents != null)
          _OptionalValue(Strings.price, _formatPrice(copy.purchasePriceCents!)),
        _OptionalValue(Strings.purchasePlace, copy.purchasePlace),
      ],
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

String _formatPrice(int cents) {
  final euros = cents ~/ 100;
  final remainingCents = (cents % 100).toString().padLeft(2, '0');
  return '$euros,$remainingCents €';
}

class _AddCopyDialog extends StatefulWidget {
  const _AddCopyDialog();

  @override
  State<_AddCopyDialog> createState() => _AddCopyDialogState();
}

class _AddCopyDialogState extends State<_AddCopyDialog> {
  final _formKey = GlobalKey<FormState>();
  final _priceController = TextEditingController();
  final _placeController = TextEditingController();
  DateTime? _purchaseDate;

  @override
  void dispose() {
    _priceController.dispose();
    _placeController.dispose();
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
    final today = DateTime.now();
    final date = await showDatePicker(
      context: context,
      initialDate: _purchaseDate ?? today,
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

  void _save() {
    if (!_formKey.currentState!.validate()) {
      return;
    }
    final price = _priceController.text.trim();
    Navigator.pop(
      context,
      CopyDraft(
        ownership: 'owned',
        purchaseDate: _purchaseDate,
        purchasePriceCents: price.isEmpty ? null : parsePriceToCents(price),
        purchasePlace: _placeController.text,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: const Text(Strings.addCopy),
      content: Form(
        key: _formKey,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            ListTile(
              contentPadding: EdgeInsets.zero,
              title: const Text(Strings.purchaseDate),
              subtitle: Text(
                _purchaseDate == null
                    ? Strings.choosePurchaseDate
                    : _dateLabel(_purchaseDate!),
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
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: const Text(Strings.cancel),
        ),
        FilledButton(onPressed: _save, child: const Text(Strings.saveBook)),
      ],
    );
  }
}
