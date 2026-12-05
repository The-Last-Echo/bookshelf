import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/providers.dart';
import '../../core/strings.dart';
import '../../domain/isbn.dart';
import '../../domain/models/copy.dart';
import '../../domain/models/edition.dart';
import '../../domain/price.dart';

class AddBookScreen extends ConsumerStatefulWidget {
  const AddBookScreen({super.key});

  @override
  ConsumerState<AddBookScreen> createState() => _AddBookScreenState();
}

class _AddBookScreenState extends ConsumerState<AddBookScreen> {
  final _formKey = GlobalKey<FormState>();
  final _titleController = TextEditingController();
  final _authorController = TextEditingController();
  final _genreController = TextEditingController();
  final _isbnController = TextEditingController();
  final _publisherController = TextEditingController();
  final _pageCountController = TextEditingController();
  final _languageController = TextEditingController();
  final _summaryController = TextEditingController();
  final _priceController = TextEditingController();
  final _purchasePlaceController = TextEditingController();
  final List<String> _authors = [];
  final List<String> _genres = [];
  DateTime? _purchaseDate;
  bool _isSaving = false;

  @override
  void dispose() {
    _titleController.dispose();
    _authorController.dispose();
    _genreController.dispose();
    _isbnController.dispose();
    _publisherController.dispose();
    _pageCountController.dispose();
    _languageController.dispose();
    _summaryController.dispose();
    _priceController.dispose();
    _purchasePlaceController.dispose();
    super.dispose();
  }

  void _addName(TextEditingController controller, List<String> names) {
    final name = controller.text.trim();
    if (name.isEmpty) {
      return;
    }
    setState(() {
      names.add(name);
      controller.clear();
    });
  }

  Future<void> _selectPurchaseDate() async {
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

  String? _validateIsbn(String? value) {
    if (value == null || value.trim().isEmpty) {
      return null;
    }
    try {
      normalizeIsbn(value);
      return null;
    } on InvalidIsbnException {
      return Strings.invalidIsbn;
    }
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

  String? _validatePageCount(String? value) {
    if (value == null || value.trim().isEmpty) {
      return null;
    }
    final pageCount = int.tryParse(value);
    if (pageCount == null || pageCount < 0) {
      return Strings.invalidPageCount;
    }
    return null;
  }

  Future<void> _submit() async {
    if (_isSaving || !_formKey.currentState!.validate()) {
      return;
    }

    setState(() => _isSaving = true);
    try {
      final rawIsbn = _isbnController.text.trim();
      final isbn = rawIsbn.isEmpty ? null : normalizeIsbn(rawIsbn);
      if (isbn != null) {
        final existing = await ref
            .read(workRepositoryProvider)
            .findEditionByIsbn(isbn);
        if (!mounted) {
          return;
        }
        if (existing != null) {
          final confirmed = await showDialog<bool>(
            context: context,
            builder: (context) => AlertDialog(
              title: const Text(Strings.duplicateIsbnTitle),
              content: Text(Strings.duplicateIsbnConfirmation(isbn)),
              actions: [
                TextButton(
                  onPressed: () => Navigator.pop(context, false),
                  child: const Text(Strings.cancel),
                ),
                FilledButton(
                  onPressed: () => Navigator.pop(context, true),
                  child: const Text(Strings.addAnyway),
                ),
              ],
            ),
          );
          if (confirmed != true) {
            return;
          }
        }
      }

      final priceText = _priceController.text.trim();
      final price = priceText.isEmpty ? 0 : parsePriceToCents(priceText);
      await ref
          .read(workRepositoryProvider)
          .createWork(
            title: _titleController.text,
            authors: _authors,
            genres: _genres,
            summary: _summaryController.text.trim(),
            edition: EditionDraft(
              isbn: isbn,
              publisher: _publisherController.text.trim(),
              pageCount: int.tryParse(_pageCountController.text.trim()) ?? 0,
              language: _languageController.text.trim(),
              coverPath: '',
            ),
            copy: CopyDraft(
              ownership: 'owned',
              purchaseDate: _purchaseDate ?? DateTime.now().toUtc(),
              purchasePriceCents: price,
              purchasePlace: _purchasePlaceController.text.trim(),
              condition: 'unknown',
            ),
          );
      if (mounted) {
        context.go('/library');
      }
    } on Object catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text('${Strings.saveFailed} $error')));
      }
    } finally {
      if (mounted) {
        setState(() => _isSaving = false);
      }
    }
  }

  String _dateLabel(DateTime date) {
    final day = date.day.toString().padLeft(2, '0');
    final month = date.month.toString().padLeft(2, '0');
    return '$day/$month/${date.year}';
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text(Strings.addBookTitle)),
      body: Form(
        key: _formKey,
        child: ListView(
          padding: const EdgeInsets.all(16),
          children: [
            TextFormField(
              key: const ValueKey('book-title'),
              controller: _titleController,
              decoration: const InputDecoration(labelText: Strings.title),
              validator: (value) => value == null || value.trim().isEmpty
                  ? Strings.titleRequired
                  : null,
            ),
            const SizedBox(height: 16),
            _NameEditor(
              label: Strings.authors,
              hint: Strings.addAuthor,
              controller: _authorController,
              names: _authors,
              onAdd: () => _addName(_authorController, _authors),
              onRemove: (name) => setState(() => _authors.remove(name)),
            ),
            const SizedBox(height: 16),
            _NameEditor(
              label: Strings.genres,
              hint: Strings.addGenre,
              controller: _genreController,
              names: _genres,
              onAdd: () => _addName(_genreController, _genres),
              onRemove: (name) => setState(() => _genres.remove(name)),
            ),
            const SizedBox(height: 16),
            TextFormField(
              key: const ValueKey('book-isbn'),
              controller: _isbnController,
              decoration: const InputDecoration(labelText: Strings.isbn),
              validator: _validateIsbn,
            ),
            const SizedBox(height: 16),
            TextFormField(
              controller: _publisherController,
              decoration: const InputDecoration(labelText: Strings.publisher),
            ),
            const SizedBox(height: 16),
            TextFormField(
              controller: _pageCountController,
              decoration: const InputDecoration(labelText: Strings.pageCount),
              keyboardType: TextInputType.number,
              inputFormatters: [FilteringTextInputFormatter.digitsOnly],
              validator: _validatePageCount,
            ),
            const SizedBox(height: 16),
            TextFormField(
              controller: _languageController,
              decoration: const InputDecoration(labelText: Strings.language),
            ),
            const SizedBox(height: 16),
            TextFormField(
              controller: _summaryController,
              decoration: const InputDecoration(labelText: Strings.summary),
              minLines: 2,
              maxLines: 5,
            ),
            const SizedBox(height: 8),
            ExpansionTile(
              title: const Text(Strings.purchase),
              children: [
                ListTile(
                  title: const Text(Strings.purchaseDate),
                  subtitle: Text(
                    _purchaseDate == null
                        ? Strings.choosePurchaseDate
                        : _dateLabel(_purchaseDate!),
                  ),
                  trailing: const Icon(Icons.calendar_today),
                  onTap: _selectPurchaseDate,
                ),
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 16),
                  child: TextFormField(
                    key: const ValueKey('book-price'),
                    controller: _priceController,
                    decoration: const InputDecoration(labelText: Strings.price),
                    keyboardType: const TextInputType.numberWithOptions(
                      decimal: true,
                    ),
                    validator: _validatePrice,
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 8, 16, 16),
                  child: TextFormField(
                    controller: _purchasePlaceController,
                    decoration: const InputDecoration(
                      labelText: Strings.purchasePlace,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 16),
            FilledButton(
              key: const ValueKey('book-save'),
              onPressed: _isSaving ? null : _submit,
              child: _isSaving
                  ? const Text(Strings.loading)
                  : const Text(Strings.saveBook),
            ),
          ],
        ),
      ),
    );
  }
}

class _NameEditor extends StatelessWidget {
  const _NameEditor({
    required this.label,
    required this.hint,
    required this.controller,
    required this.names,
    required this.onAdd,
    required this.onRemove,
  });

  final String label;
  final String hint;
  final TextEditingController controller;
  final List<String> names;
  final VoidCallback onAdd;
  final ValueChanged<String> onRemove;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(label, style: Theme.of(context).textTheme.titleMedium),
        Row(
          children: [
            Expanded(
              child: TextField(
                controller: controller,
                decoration: InputDecoration(hintText: hint),
                onSubmitted: (_) => onAdd(),
              ),
            ),
            IconButton(
              tooltip: hint,
              onPressed: onAdd,
              icon: const Icon(Icons.add),
            ),
          ],
        ),
        if (names.isNotEmpty)
          Wrap(
            spacing: 8,
            children: names
                .map(
                  (name) => InputChip(
                    label: Text(name),
                    onDeleted: () => onRemove(name),
                    deleteButtonTooltipMessage: Strings.remove,
                  ),
                )
                .toList(),
          ),
      ],
    );
  }
}
