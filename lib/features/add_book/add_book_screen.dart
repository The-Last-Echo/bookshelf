import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/providers.dart';
import '../../core/loan_error_messages.dart';
import '../../core/technical_error_dialog.dart';
import '../../core/strings.dart';
import '../../core/work_error_messages.dart';
import '../../domain/isbn.dart';
import '../../domain/models/copy.dart';
import '../../domain/models/edition.dart';
import '../../domain/models/book_metadata.dart';
import '../../domain/models/loan_rules.dart';
import '../../domain/repositories/loan_errors.dart';
import '../../domain/repositories/work_errors.dart';
import '../../domain/models/work.dart';
import '../../domain/price.dart';
import '../loans/loan_date_picker_tile.dart';
import '../loans/person_name_field.dart';
import '../scanner/isbn_scanner.dart';

class AddBookScreen extends ConsumerStatefulWidget {
  const AddBookScreen({
    super.key,
    this.editWorkId,
    this.editionWorkId,
    this.editEditionId,
  }) : assert(editWorkId == null || editionWorkId == null),
       assert(editEditionId == null || editionWorkId != null);

  final String? editWorkId;
  final String? editionWorkId;
  final String? editEditionId;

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
  final _conditionController = TextEditingController();
  final _borrowedFromController = TextEditingController();
  final List<String> _authors = [];
  final List<String> _genres = [];
  DateTime? _purchaseDate;
  String _ownership = 'owned';
  late DateTime _borrowStartedOn = calendarDate(
    ref.read(clockProvider)().toLocal(),
  );
  DateTime? _borrowDueOn;
  bool _loanDateErrorsVisible = false;
  Work? _workToEdit;
  Edition? _editionToEdit;
  bool _isLoading = false;
  bool _includeCopy = false;
  bool _isSaving = false;

  bool get _isEditing => widget.editWorkId != null;

  bool get _isEditingEdition => widget.editEditionId != null;

  bool get _isAddingEdition =>
      widget.editionWorkId != null && !_isEditingEdition;

  @override
  void initState() {
    super.initState();
    if (_isEditing) {
      _isLoading = true;
      Future<void>.microtask(_loadWork);
    } else if (_isEditingEdition) {
      _isLoading = true;
      Future<void>.microtask(_loadEdition);
    }
  }

  Future<void> _loadEdition() async {
    try {
      final detail = await ref.read(
        watchWorkProvider(widget.editionWorkId!).future,
      );
      if (!mounted) {
        return;
      }
      final edition = detail?.editions
          .map((item) => item.edition)
          .where((item) => item.id == widget.editEditionId)
          .firstOrNull;
      if (edition == null) {
        context.go('/library/${widget.editionWorkId}');
        return;
      }
      _editionToEdit = edition;
      _isbnController.text = edition.isbn ?? '';
      _publisherController.text = edition.publisher ?? '';
      _pageCountController.text = edition.pageCount?.toString() ?? '';
      _languageController.text = edition.language ?? '';
      setState(() => _isLoading = false);
    } on Object catch (error) {
      if (!mounted) {
        return;
      }
      setState(() => _isLoading = false);
      await showTechnicalErrorDialog(
        context,
        message: Strings.loadingFailed,
        error: error,
      );
    }
  }

  Future<void> _loadWork() async {
    try {
      final work = await ref
          .read(workRepositoryProvider)
          .getWork(widget.editWorkId!);
      if (!mounted) {
        return;
      }
      if (work == null) {
        context.go('/library');
        return;
      }
      _workToEdit = work;
      _titleController.text = work.title;
      _summaryController.text = work.summary ?? '';
      _authors.addAll(work.authors.map((author) => author.name));
      _genres.addAll(work.genres.map((genre) => genre.name));
      setState(() => _isLoading = false);
    } on Object catch (error) {
      if (!mounted) {
        return;
      }
      setState(() => _isLoading = false);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('${Strings.loadingFailed} $error')),
      );
    }
  }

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
    _conditionController.dispose();
    _borrowedFromController.dispose();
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

  Future<void> _searchOnline() async {
    final metadata = await context.push<BookMetadata>(
      '/library/add/online-search',
    );
    if (metadata == null || !mounted) return;
    setState(() {
      _titleController.text = metadata.title;
      _authors
        ..clear()
        ..addAll(metadata.authors);
      _isbnController.text =
          metadata.isbn13 ?? metadata.isbns.firstOrNull ?? '';
      _publisherController.text = metadata.publisher ?? '';
      _pageCountController.text = metadata.pageCount?.toString() ?? '';
      _languageController.text = metadata.language ?? '';
      _summaryController.text = metadata.description ?? '';
    });
  }

  Future<void> _scanIsbn() async {
    final isbn = await ref.read(isbnScannerProvider).scan(context);
    if (isbn == null || !mounted) {
      return;
    }
    setState(() => _isbnController.text = isbn);
  }

  Future<void> _selectPurchaseDate() async {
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

  Future<void> _selectBorrowDate({required bool dueDate}) async {
    final initial = dueDate
        ? (_borrowDueOn ?? _borrowStartedOn)
        : _borrowStartedOn;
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
          _borrowDueOn = calendarDate(date);
        } else {
          _borrowStartedOn = calendarDate(date);
        }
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
    if (_isSaving || _isLoading) {
      return;
    }

    final includesCopy =
        !_isEditing &&
        !_isEditingEdition &&
        (!_isAddingEdition || _includeCopy);
    setState(() => _loanDateErrorsVisible = true);
    if (!_formKey.currentState!.validate()) {
      return;
    }
    final today = calendarDate(ref.read(clockProvider)().toLocal());
    if (includesCopy &&
        _ownership == 'borrowed' &&
        (_borrowStartedOn.isAfter(today) ||
            (_borrowDueOn != null &&
                _borrowDueOn!.isBefore(_borrowStartedOn)))) {
      return;
    }

    setState(() => _isSaving = true);
    try {
      final rawIsbn = _isbnController.text.trim();
      final isbn = rawIsbn.isEmpty ? null : normalizeIsbn(rawIsbn);
      final repository = ref.read(workRepositoryProvider);
      if (isbn != null && !_isEditingEdition) {
        final existing = await repository.findEditionByIsbn(isbn);
        if (!mounted) {
          return;
        }
        if (existing != null) {
          final choice = await showDialog<_DuplicateIsbnChoice>(
            context: context,
            builder: (context) => AlertDialog(
              title: const Text(Strings.duplicateIsbnTitle),
              content: Text(Strings.duplicateIsbnConfirmation(isbn)),
              actions: [
                TextButton(
                  onPressed: () =>
                      Navigator.pop(context, _DuplicateIsbnChoice.cancel),
                  child: const Text(Strings.cancel),
                ),
                FilledButton(
                  onPressed: () =>
                      Navigator.pop(context, _DuplicateIsbnChoice.createAnyway),
                  child: const Text(Strings.addAnyway),
                ),
                FilledButton(
                  onPressed: () =>
                      Navigator.pop(context, _DuplicateIsbnChoice.addCopy),
                  child: const Text(Strings.addCopyToThisBook),
                ),
              ],
            ),
          );
          if (choice == _DuplicateIsbnChoice.addCopy) {
            await repository.addCopy(existing.id, _copyDraft());
            ref.invalidate(previousPersonNamesProvider);
            if (mounted) {
              context.go('/library/${existing.workId}');
            }
            return;
          }
          if (choice != _DuplicateIsbnChoice.createAnyway) {
            return;
          }
        }
      }

      if (_isEditingEdition) {
        await repository.updateEdition(
          _editionToEdit!.id,
          isbn: isbn,
          publisher: _publisherController.text,
          pageCount: int.tryParse(_pageCountController.text.trim()),
          language: _languageController.text,
        );
        if (mounted) {
          context.go('/library/${widget.editionWorkId}');
        }
      } else if (_isEditing) {
        await repository.updateWork(
          _workToEdit!.copyWith(
            title: _titleController.text,
            summary: _summaryController.text,
          ),
          authors: _authors,
          genres: _genres,
        );
        if (mounted) {
          context.go('/library');
        }
      } else if (_isAddingEdition) {
        final edition = await repository.addEdition(
          widget.editionWorkId!,
          _editionDraft(isbn),
          copy: _includeCopy ? _copyDraft() : null,
        );
        if (_includeCopy) {
          ref.invalidate(previousPersonNamesProvider);
        }
        if (mounted) {
          context.go('/library/${edition.workId}');
        }
      } else {
        await repository.createWork(
          title: _titleController.text,
          authors: _authors,
          genres: _genres,
          summary: _summaryController.text,
          edition: _editionDraft(isbn),
          copy: _copyDraft(),
        );
        ref.invalidate(previousPersonNamesProvider);
        if (mounted) {
          context.go('/library');
        }
      }
    } on Object catch (error) {
      if (mounted) {
        if (error is WorkRepositoryException) {
          ScaffoldMessenger.of(context)
              .showSnackBar(SnackBar(content: Text(workErrorMessage(error))));
        } else if (error is LoanRepositoryException) {
          ScaffoldMessenger.of(context)
              .showSnackBar(SnackBar(content: Text(loanErrorMessage(error))));
        } else if (_isEditingEdition) {
          await showTechnicalErrorDialog(
            context,
            message: Strings.editionCopyOperationFailed,
            error: error,
          );
        } else {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(content: Text('${Strings.saveFailed} $error')),
          );
        }
      }
    } finally {
      if (mounted) {
        setState(() => _isSaving = false);
      }
    }
  }

  EditionDraft _editionDraft(String? isbn) => EditionDraft(
    isbn: isbn,
    publisher: _publisherController.text,
    pageCount: int.tryParse(_pageCountController.text.trim()),
    language: _languageController.text,
  );

  CopyDraft _copyDraft() {
    final priceText = _priceController.text.trim();
    return CopyDraft(
      ownership: _ownership,
      borrowDraft: _ownership == 'borrowed'
          ? BorrowDraft(
              personName: _borrowedFromController.text,
              startedOn: _borrowStartedOn,
              dueOn: _borrowDueOn,
            )
          : null,
      purchaseDate: _ownership == 'owned' ? _purchaseDate : null,
      purchasePriceCents: _ownership == 'owned' && priceText.isNotEmpty
          ? parsePriceToCents(priceText)
          : null,
      purchasePlace: _ownership == 'owned'
          ? _purchasePlaceController.text
          : null,
      condition: _conditionController.text,
    );
  }

  String _dateLabel(DateTime date) {
    final day = date.day.toString().padLeft(2, '0');
    final month = date.month.toString().padLeft(2, '0');
    return '$day/$month/${date.year}';
  }

  @override
  Widget build(BuildContext context) {
    final includesCopy =
        !_isEditing &&
        !_isEditingEdition &&
        (!_isAddingEdition || _includeCopy);
    final today = calendarDate(ref.watch(clockProvider)().toLocal());
    if (_isLoading) {
      return Scaffold(
        appBar: AppBar(title: const Text(Strings.loading)),
        body: const Center(child: CircularProgressIndicator()),
      );
    }
    return Scaffold(
      appBar: AppBar(
        title: Text(
          _isEditing
              ? Strings.editBook
              : _isEditingEdition
              ? Strings.editEditionTitle
              : _isAddingEdition
              ? Strings.addEditionTitle
              : Strings.addBookTitle,
        ),
      ),
      body: Form(
        key: _formKey,
        child: SingleChildScrollView(
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                if (!_isEditing && !_isAddingEdition)
                  Align(
                    alignment: Alignment.centerRight,
                    child: TextButton.icon(
                      key: const ValueKey('search-online-book'),
                      onPressed: _searchOnline,
                      icon: const Icon(Icons.search),
                      label: const Text(Strings.searchOnline),
                    ),
                  ),
                if (!_isAddingEdition && !_isEditingEdition) ...[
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
                ],
                if (!_isEditing) ...[
                  TextFormField(
                    key: const ValueKey('book-isbn'),
                    controller: _isbnController,
                    decoration: InputDecoration(
                      labelText: Strings.isbn,
                      suffixIcon: IconButton(
                        key: const ValueKey('scan-book-isbn'),
                        tooltip: Strings.scannerTitle,
                        onPressed: _scanIsbn,
                        icon: const Icon(Icons.document_scanner),
                      ),
                    ),
                    validator: _validateIsbn,
                  ),
                  const SizedBox(height: 16),
                  TextFormField(
                    controller: _publisherController,
                    key: const ValueKey('edition-publisher'),
                    decoration: const InputDecoration(
                      labelText: Strings.publisher,
                    ),
                  ),
                  const SizedBox(height: 16),
                  TextFormField(
                    controller: _pageCountController,
                    key: const ValueKey('edition-page-count'),
                    decoration: const InputDecoration(
                      labelText: Strings.pageCount,
                    ),
                    keyboardType: TextInputType.number,
                    inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                    validator: _validatePageCount,
                  ),
                  const SizedBox(height: 16),
                  TextFormField(
                    controller: _languageController,
                    key: const ValueKey('edition-language'),
                    decoration: const InputDecoration(
                      labelText: Strings.language,
                    ),
                  ),
                ],
                if (!_isAddingEdition && !_isEditingEdition) ...[
                  const SizedBox(height: 16),
                  TextFormField(
                    controller: _summaryController,
                    decoration: const InputDecoration(
                      labelText: Strings.summary,
                    ),
                    minLines: 2,
                    maxLines: 5,
                  ),
                ],
                if (_isAddingEdition)
                  SwitchListTile(
                    value: _includeCopy,
                    onChanged: (value) => setState(() => _includeCopy = value),
                    title: const Text(Strings.addCopyWithEdition),
                  ),
                if (includesCopy) ...[
                  const SizedBox(height: 16),
                  TextFormField(
                    key: const ValueKey('copy-condition'),
                    controller: _conditionController,
                    decoration: const InputDecoration(
                      labelText: Strings.copyCondition,
                    ),
                  ),
                ],
                if (includesCopy) ...[
                  const SizedBox(height: 16),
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
                  if (_ownership == 'borrowed') ...[
                    PersonNameField(
                      fieldKey: const ValueKey('borrow-person-name'),
                      label: Strings.borrowedFromLabel,
                      onChanged: (value) =>
                          _borrowedFromController.text = value,
                      validator: (value) =>
                          value == null || value.trim().isEmpty
                          ? Strings.loanPersonRequired
                          : null,
                    ),
                    LoanDatePickerTile(
                      key: const ValueKey('borrow-start-date'),
                      label: Strings.borrowedStartDate,
                      date: _borrowStartedOn,
                      onTap: () => _selectBorrowDate(dueDate: false),
                      errorMessage:
                          _loanDateErrorsVisible &&
                              _borrowStartedOn.isAfter(today)
                          ? Strings.loanStartDateInFuture
                          : null,
                    ),
                    LoanDatePickerTile(
                      key: const ValueKey('borrow-due-date'),
                      label: Strings.loanDueDate,
                      date: _borrowDueOn,
                      emptyLabel: Strings.noLoanDueDate,
                      onTap: () => _selectBorrowDate(dueDate: true),
                      onClear: _borrowDueOn == null
                          ? null
                          : () => setState(() => _borrowDueOn = null),
                      errorMessage:
                          _loanDateErrorsVisible &&
                              _borrowDueOn != null &&
                              _borrowDueOn!.isBefore(_borrowStartedOn)
                          ? Strings.loanDueDateBeforeStart
                          : null,
                    ),
                  ],
                ],
                if (includesCopy && _ownership == 'owned')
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
                        trailing: _purchaseDate == null
                            ? const Icon(Icons.calendar_today)
                            : IconButton(
                                key: const ValueKey('clear-book-purchase-date'),
                                tooltip: Strings.clearPurchaseDate,
                                onPressed: () =>
                                    setState(() => _purchaseDate = null),
                                icon: const Icon(Icons.clear),
                              ),
                        onTap: _selectPurchaseDate,
                      ),
                      Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 16),
                        child: TextFormField(
                          key: const ValueKey('book-price'),
                          controller: _priceController,
                          decoration: const InputDecoration(
                            labelText: Strings.price,
                          ),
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
                  onPressed: _isSaving || _isLoading ? null : _submit,
                  child: _isSaving
                      ? const Text(Strings.loading)
                      : Text(
                          _isEditing || _isEditingEdition
                              ? Strings.saveChanges
                              : Strings.saveBook,
                        ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

enum _DuplicateIsbnChoice { addCopy, createAnyway, cancel }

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
