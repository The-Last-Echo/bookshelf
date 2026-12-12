import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/loan_error_messages.dart';
import '../../core/providers.dart';
import '../../core/strings.dart';
import '../../domain/models/copy.dart';
import '../../domain/models/copy_holding.dart';
import '../../domain/models/loan.dart';
import '../../domain/models/loan_rules.dart';
import '../../domain/repositories/loan_errors.dart';
import '../loans/loan_date_picker_tile.dart';
import '../loans/person_name_field.dart';

class LoanCopyDetails extends ConsumerWidget {
  const LoanCopyDetails({
    required this.copy,
    required this.copyNumber,
    required this.loans,
    required this.today,
    required this.onEditCopy,
    required this.onDeleteCopy,
    super.key,
  });

  final Copy copy;
  final int copyNumber;
  final List<Loan>? loans;
  final DateTime today;
  final ValueChanged<Copy> onEditCopy;
  final ValueChanged<Copy> onDeleteCopy;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    if (loans == null) {
      return Text('${Strings.copyNumber(copyNumber)} : ${Strings.loading}');
    }
    final holding = calculateCopyHolding(
      copy: copy,
      loans: loans!,
      today: today,
    );
    final loan = holding.loan;
    final situation = switch (holding.status) {
      CopyHoldingStatus.possede => Strings.copyOwned,
      CopyHoldingStatus.pretee => _activeLoanLabel(loan!, Strings.loanPersonTo),
      CopyHoldingStatus.empruntee => _activeLoanLabel(
        loan!,
        Strings.loanPersonFrom,
      ),
      CopyHoldingStatus.rendue =>
        '${Strings.loanStatusReturnedOn} ${Strings.formatDate(loan!.returnedOn!)}',
    };

    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 8),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            Strings.copyNumber(copyNumber),
            style: Theme.of(context).textTheme.titleMedium,
          ),
          const SizedBox(height: 4),
          Text(situation),
          if (holding.isOverdue)
            Semantics(
              label: Strings.overdueLoan,
              liveRegion: true,
              child: Chip(
                avatar: const Icon(Icons.warning_amber_rounded),
                label: const Text(Strings.overdueLoan),
                backgroundColor: Theme.of(context).colorScheme.errorContainer,
                labelStyle: TextStyle(
                  color: Theme.of(context).colorScheme.onErrorContainer,
                  fontWeight: FontWeight.bold,
                ),
              ),
            ),
          _copyActions(context, ref, holding),
          if (copy.ownership == 'owned') ...[
            if (copy.purchaseDate != null)
              _CopyMetadata(
                label: Strings.purchasedOn,
                value: Strings.formatDate(copy.purchaseDate!),
              ),
            if (copy.purchasePriceCents != null)
              _CopyMetadata(
                label: Strings.price,
                value: _formatPrice(copy.purchasePriceCents!),
              ),
            if (copy.purchasePlace case final place?
                when place.trim().isNotEmpty)
              _CopyMetadata(label: Strings.purchasePlace, value: place.trim()),
          ],
          if (copy.condition case final condition?
              when condition.trim().isNotEmpty)
            _CopyMetadata(
              label: Strings.copyCondition,
              value: condition.trim(),
            ),
        ],
      ),
    );
  }

  Widget _copyActions(
    BuildContext context,
    WidgetRef ref,
    CopyHolding holding,
  ) {
    return Wrap(
      spacing: 8,
      children: [
        PopupMenuButton<_CopyAction>(
          key: ValueKey('copy-actions-${copy.id}'),
          tooltip: Strings.edit,
          onSelected: (action) {
            switch (action) {
              case _CopyAction.edit:
                onEditCopy(copy);
              case _CopyAction.delete:
                onDeleteCopy(copy);
            }
          },
          itemBuilder: (context) => [
            const PopupMenuItem(
              value: _CopyAction.edit,
              child: Text(Strings.edit),
            ),
            const PopupMenuItem(
              value: _CopyAction.delete,
              child: Text(Strings.remove),
            ),
          ],
        ),
        ...switch (holding.status) {
          CopyHoldingStatus.possede => [
            TextButton(
              key: ValueKey('lend-copy-${copy.id}'),
              onPressed: () async {
                final saved = await showDialog<bool>(
                  context: context,
                  builder: (context) => LendCopyDialog(copyId: copy.id),
                );
                if (saved == true) {
                  ref.invalidate(previousPersonNamesProvider);
                }
              },
              child: const Text(Strings.lendCopy),
            ),
          ],
          CopyHoldingStatus.pretee => [
            TextButton(
              key: ValueKey('return-loan-${holding.loan!.id}'),
              onPressed: () => showDialog<bool>(
                context: context,
                builder: (context) => ReturnLoanDialog(loan: holding.loan!),
              ),
              child: const Text(Strings.markLoanReturned),
            ),
            TextButton(
              key: ValueKey('edit-due-date-${holding.loan!.id}'),
              onPressed: () => showDialog<bool>(
                context: context,
                builder: (context) =>
                    EditLoanDueDateDialog(loan: holding.loan!),
              ),
              child: const Text(Strings.editLoanDueDate),
            ),
          ],
          CopyHoldingStatus.empruntee => [
            TextButton(
              key: ValueKey('return-loan-${holding.loan!.id}'),
              onPressed: () => showDialog<bool>(
                context: context,
                builder: (context) => ReturnLoanDialog(loan: holding.loan!),
              ),
              child: const Text(Strings.returnBorrowedCopy),
            ),
          ],
          CopyHoldingStatus.rendue => const [],
        },
      ],
    );
  }
}

enum _CopyAction { edit, delete }

class LoanHistorySection extends ConsumerWidget {
  const LoanHistorySection({
    required this.loans,
    required this.today,
    super.key,
  });

  final List<Loan> loans;
  final DateTime today;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    if (loans.isEmpty) {
      return const SizedBox.shrink();
    }

    return Column(
      key: const ValueKey('loan-history'),
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const SizedBox(height: 16),
        Text(
          Strings.loanHistory,
          style: Theme.of(context).textTheme.titleLarge,
        ),
        for (final loan in loans)
          ListTile(
            contentPadding: EdgeInsets.zero,
            title: Text(
              Strings.loanHistoryTitle(
                loan.direction == LoanDirection.lent
                    ? Strings.loanPersonTo
                    : Strings.loanPersonFrom,
                loan.personName,
              ),
            ),
            subtitle: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  '${Strings.loanStartDate} : ${Strings.formatDate(loan.startedOn)}',
                ),
                if (loan.dueOn case final dueOn?)
                  Text('${Strings.loanDueDate} : ${Strings.formatDate(dueOn)}'),
                if (loan.returnedOn case final returnedOn?)
                  Text(
                    '${Strings.loanStatusReturnedOn} ${Strings.formatDate(returnedOn)}',
                  ),
                Text(_loanStatus(loan.statusOn(today))),
              ],
            ),
            trailing: loan.direction == LoanDirection.lent
                ? IconButton(
                    key: ValueKey('delete-loan-${loan.id}'),
                    tooltip: Strings.deleteLoan,
                    onPressed: () async {
                      final deleted = await showDialog<bool>(
                        context: context,
                        builder: (context) => DeleteLoanDialog(loanId: loan.id),
                      );
                      if (deleted == true) {
                        ref.invalidate(previousPersonNamesProvider);
                      }
                    },
                    icon: const Icon(Icons.delete_outline),
                  )
                : null,
          ),
      ],
    );
  }
}

class LendCopyDialog extends ConsumerStatefulWidget {
  const LendCopyDialog({required this.copyId, super.key});

  final String copyId;

  @override
  ConsumerState<LendCopyDialog> createState() => _LendCopyDialogState();
}

class _LendCopyDialogState extends ConsumerState<LendCopyDialog> {
  final _formKey = GlobalKey<FormState>();
  late DateTime _startedOn = calendarDate(ref.read(clockProvider)().toLocal());
  DateTime? _dueOn;
  String _personName = '';
  String? _errorMessage;
  bool _dateErrorsVisible = false;
  bool _saving = false;

  DateTime get _today => calendarDate(ref.read(clockProvider)().toLocal());

  Future<void> _pickDate({required bool dueDate}) async {
    final initial = dueDate ? (_dueOn ?? _startedOn) : _startedOn;
    final selected = await showDatePicker(
      context: context,
      initialDate: localLoanDate(initial),
      firstDate: DateTime(1800),
      lastDate: DateTime(2100),
      helpText: dueDate ? Strings.loanDueDate : Strings.loanStartDate,
      cancelText: Strings.cancel,
      confirmText: Strings.confirm,
    );
    if (selected == null || !mounted) {
      return;
    }
    setState(() {
      if (dueDate) {
        _dueOn = calendarDate(selected);
      } else {
        _startedOn = calendarDate(selected);
      }
    });
  }

  Future<void> _save() async {
    setState(() {
      _dateErrorsVisible = true;
      _errorMessage = null;
    });
    if (!_formKey.currentState!.validate() ||
        _startedOn.isAfter(_today) ||
        (_dueOn != null && _dueOn!.isBefore(_startedOn))) {
      return;
    }
    setState(() => _saving = true);
    try {
      await ref
          .read(loanRepositoryProvider)
          .lendCopy(widget.copyId, _personName, _startedOn, _dueOn);
      if (mounted) {
        Navigator.pop(context, true);
      }
    } on LoanRepositoryException catch (error) {
      if (mounted) {
        setState(() => _errorMessage = loanErrorMessage(error));
      }
    } on Object {
      if (mounted) {
        setState(() => _errorMessage = Strings.loanOperationFailed);
      }
    } finally {
      if (mounted) {
        setState(() => _saving = false);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final startError = _dateErrorsVisible && _startedOn.isAfter(_today)
        ? Strings.loanStartDateInFuture
        : null;
    final dueError =
        _dateErrorsVisible && _dueOn != null && _dueOn!.isBefore(_startedOn)
        ? Strings.loanDueDateBeforeStart
        : null;
    return AlertDialog(
      key: const ValueKey('lend-copy-dialog'),
      title: const Text(Strings.lendCopy),
      content: Form(
        key: _formKey,
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              PersonNameField(
                fieldKey: const ValueKey('loan-person-name'),
                label: Strings.lentToLabel,
                onChanged: (value) => _personName = value,
                validator: (value) => value == null || value.trim().isEmpty
                    ? Strings.loanPersonRequired
                    : null,
              ),
              LoanDatePickerTile(
                key: const ValueKey('loan-start-date'),
                label: Strings.loanStartDate,
                date: _startedOn,
                onTap: () => _pickDate(dueDate: false),
                errorMessage: startError,
              ),
              LoanDatePickerTile(
                key: const ValueKey('loan-due-date'),
                label: Strings.loanDueDate,
                date: _dueOn,
                emptyLabel: Strings.noLoanDueDate,
                onTap: () => _pickDate(dueDate: true),
                onClear: _dueOn == null
                    ? null
                    : () => setState(() => _dueOn = null),
                errorMessage: dueError,
              ),
              if (_errorMessage case final message?)
                _DialogError(message: message),
            ],
          ),
        ),
      ),
      actions: [
        TextButton(
          onPressed: _saving ? null : () => Navigator.pop(context),
          child: const Text(Strings.cancel),
        ),
        FilledButton(
          key: const ValueKey('loan-confirm'),
          onPressed: _saving ? null : _save,
          child: Text(_saving ? Strings.loading : Strings.confirm),
        ),
      ],
    );
  }
}

class ReturnLoanDialog extends ConsumerStatefulWidget {
  const ReturnLoanDialog({required this.loan, super.key});

  final Loan loan;

  @override
  ConsumerState<ReturnLoanDialog> createState() => _ReturnLoanDialogState();
}

class _ReturnLoanDialogState extends ConsumerState<ReturnLoanDialog> {
  late DateTime _returnedOn = calendarDate(ref.read(clockProvider)().toLocal());
  bool _showDateError = false;
  bool _saving = false;
  String? _errorMessage;

  DateTime get _today => calendarDate(ref.read(clockProvider)().toLocal());

  Future<void> _pickDate() async {
    final selected = await showDatePicker(
      context: context,
      initialDate: localLoanDate(_returnedOn),
      firstDate: DateTime(1800),
      lastDate: DateTime(2100),
      helpText: Strings.loanReturnDate,
      cancelText: Strings.cancel,
      confirmText: Strings.confirm,
    );
    if (selected != null && mounted) {
      setState(() => _returnedOn = calendarDate(selected));
    }
  }

  Future<void> _save() async {
    setState(() {
      _showDateError = true;
      _errorMessage = null;
    });
    if (_returnedOn.isBefore(widget.loan.startedOn) ||
        _returnedOn.isAfter(_today)) {
      return;
    }
    setState(() => _saving = true);
    try {
      await ref
          .read(loanRepositoryProvider)
          .returnLoan(widget.loan.id, _returnedOn);
      if (mounted) {
        Navigator.pop(context, true);
      }
    } on LoanRepositoryException catch (error) {
      if (mounted) {
        setState(() => _errorMessage = loanErrorMessage(error));
      }
    } on Object {
      if (mounted) {
        setState(() => _errorMessage = Strings.loanOperationFailed);
      }
    } finally {
      if (mounted) {
        setState(() => _saving = false);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final dateError = !_showDateError
        ? null
        : _returnedOn.isBefore(widget.loan.startedOn)
        ? Strings.loanReturnDateBeforeStart
        : _returnedOn.isAfter(_today)
        ? Strings.loanReturnDateInFuture
        : null;
    return AlertDialog(
      key: const ValueKey('return-loan-dialog'),
      title: Text(
        widget.loan.direction == LoanDirection.lent
            ? Strings.markLoanReturned
            : Strings.returnBorrowedCopy,
      ),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          LoanDatePickerTile(
            key: const ValueKey('loan-return-date'),
            label: Strings.loanReturnDate,
            date: _returnedOn,
            onTap: _pickDate,
            errorMessage: dateError,
          ),
          if (_errorMessage case final message?) _DialogError(message: message),
        ],
      ),
      actions: [
        TextButton(
          onPressed: _saving ? null : () => Navigator.pop(context),
          child: const Text(Strings.cancel),
        ),
        FilledButton(
          key: const ValueKey('loan-confirm'),
          onPressed: _saving ? null : _save,
          child: Text(_saving ? Strings.loading : Strings.confirm),
        ),
      ],
    );
  }
}

class EditLoanDueDateDialog extends ConsumerStatefulWidget {
  const EditLoanDueDateDialog({required this.loan, super.key});

  final Loan loan;

  @override
  ConsumerState<EditLoanDueDateDialog> createState() =>
      _EditLoanDueDateDialogState();
}

class _EditLoanDueDateDialogState extends ConsumerState<EditLoanDueDateDialog> {
  DateTime? _dueOn;
  bool _showDateError = false;
  bool _saving = false;
  String? _errorMessage;

  @override
  void initState() {
    super.initState();
    _dueOn = widget.loan.dueOn;
  }

  Future<void> _pickDate() async {
    final initial = _dueOn ?? widget.loan.startedOn;
    final selected = await showDatePicker(
      context: context,
      initialDate: localLoanDate(initial),
      firstDate: DateTime(1800),
      lastDate: DateTime(2100),
      helpText: Strings.loanDueDate,
      cancelText: Strings.cancel,
      confirmText: Strings.confirm,
    );
    if (selected != null && mounted) {
      setState(() => _dueOn = calendarDate(selected));
    }
  }

  Future<void> _save() async {
    setState(() {
      _showDateError = true;
      _errorMessage = null;
    });
    if (_dueOn != null && _dueOn!.isBefore(widget.loan.startedOn)) {
      return;
    }
    setState(() => _saving = true);
    try {
      await ref.read(loanRepositoryProvider).setDueDate(widget.loan.id, _dueOn);
      if (mounted) {
        Navigator.pop(context, true);
      }
    } on LoanRepositoryException catch (error) {
      if (mounted) {
        setState(() => _errorMessage = loanErrorMessage(error));
      }
    } on Object {
      if (mounted) {
        setState(() => _errorMessage = Strings.loanOperationFailed);
      }
    } finally {
      if (mounted) {
        setState(() => _saving = false);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final dateError =
        _showDateError &&
            _dueOn != null &&
            _dueOn!.isBefore(widget.loan.startedOn)
        ? Strings.loanDueDateBeforeStart
        : null;
    return AlertDialog(
      key: const ValueKey('edit-loan-due-dialog'),
      title: const Text(Strings.editLoanDueDate),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          LoanDatePickerTile(
            key: const ValueKey('loan-due-date'),
            label: Strings.loanDueDate,
            date: _dueOn,
            emptyLabel: Strings.noLoanDueDate,
            onTap: _pickDate,
            onClear: _dueOn == null
                ? null
                : () => setState(() => _dueOn = null),
            errorMessage: dateError,
          ),
          if (_errorMessage case final message?) _DialogError(message: message),
        ],
      ),
      actions: [
        TextButton(
          onPressed: _saving ? null : () => Navigator.pop(context),
          child: const Text(Strings.cancel),
        ),
        FilledButton(
          key: const ValueKey('loan-confirm'),
          onPressed: _saving ? null : _save,
          child: Text(_saving ? Strings.loading : Strings.confirm),
        ),
      ],
    );
  }
}

class DeleteLoanDialog extends ConsumerStatefulWidget {
  const DeleteLoanDialog({required this.loanId, super.key});

  final String loanId;

  @override
  ConsumerState<DeleteLoanDialog> createState() => _DeleteLoanDialogState();
}

class _DeleteLoanDialogState extends ConsumerState<DeleteLoanDialog> {
  String? _errorMessage;
  bool _deleting = false;

  Future<void> _delete() async {
    setState(() {
      _deleting = true;
      _errorMessage = null;
    });
    try {
      await ref.read(loanRepositoryProvider).deleteLoan(widget.loanId);
      if (mounted) {
        Navigator.pop(context, true);
      }
    } on LoanRepositoryException catch (error) {
      if (mounted) {
        setState(() => _errorMessage = loanErrorMessage(error));
      }
    } on Object {
      if (mounted) {
        setState(() => _errorMessage = Strings.loanOperationFailed);
      }
    } finally {
      if (mounted) {
        setState(() => _deleting = false);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      key: const ValueKey('delete-loan-dialog'),
      title: const Text(Strings.confirmDeleteLoanTitle),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          const Text(Strings.confirmDeleteLoan),
          if (_errorMessage case final message?) _DialogError(message: message),
        ],
      ),
      actions: [
        TextButton(
          onPressed: _deleting ? null : () => Navigator.pop(context),
          child: const Text(Strings.cancel),
        ),
        FilledButton(
          key: const ValueKey('confirm-delete-loan'),
          onPressed: _deleting ? null : _delete,
          child: Text(_deleting ? Strings.loading : Strings.deleteLoan),
        ),
      ],
    );
  }
}

class _DialogError extends StatelessWidget {
  const _DialogError({required this.message});

  final String message;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(top: 8),
      child: Semantics(
        liveRegion: true,
        child: Text(
          message,
          key: const ValueKey('loan-error'),
          style: TextStyle(color: Theme.of(context).colorScheme.error),
        ),
      ),
    );
  }
}

String _activeLoanLabel(Loan loan, String direction) {
  final due = loan.dueOn == null
      ? ''
      : ' (${Strings.loanDueLabel(loan.dueOn!)})';
  return '${Strings.loanHistoryTitle(direction, loan.personName)} '
      '${Strings.loanStartLabel(loan.startedOn)}$due';
}

String _loanStatus(LoanStatus status) => switch (status) {
  LoanStatus.enCours => Strings.loanOngoing,
  LoanStatus.enRetard => Strings.overdueLoan,
  LoanStatus.rendu => Strings.loanReturned,
};

String _formatPrice(int cents) {
  final euros = cents ~/ 100;
  final remainingCents = (cents % 100).toString().padLeft(2, '0');
  return '$euros,$remainingCents €';
}

class _CopyMetadata extends StatelessWidget {
  const _CopyMetadata({required this.label, required this.value});

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) => Text('$label : $value');
}
