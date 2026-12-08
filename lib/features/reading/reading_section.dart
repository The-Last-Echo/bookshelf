import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/providers.dart';
import '../../core/strings.dart';
import '../../domain/models/reading.dart';
import '../../domain/models/reading_with_progress.dart';
import '../../domain/partial_date.dart';
import '../../domain/repositories/reading_errors.dart';
import 'half_star_rating_selector.dart';

class ReadingSection extends ConsumerWidget {
  const ReadingSection({required this.workId, super.key});

  final String workId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final readings = ref.watch(watchReadingsProvider(workId));
    return Padding(
      padding: const EdgeInsets.only(top: 24),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(Strings.reading, style: Theme.of(context).textTheme.titleLarge),
          const SizedBox(height: 8),
          readings.when(
            loading: () => const Center(child: CircularProgressIndicator()),
            error: (error, stackTrace) =>
                const Text(Strings.readingLoadingFailed),
            data: (items) =>
                _ReadingContent(workId: workId, readings: _newestFirst(items)),
          ),
        ],
      ),
    );
  }
}

class _ReadingContent extends ConsumerWidget {
  const _ReadingContent({required this.workId, required this.readings});

  final String workId;
  final List<ReadingWithProgress> readings;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    ReadingWithProgress? current;
    for (final item in readings) {
      if (item.reading.status == ReadingStatus.inProgress) {
        current = item;
        break;
      }
    }
    final activeReading = current;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (activeReading == null) ...[
          FilledButton.icon(
            key: const ValueKey('reading-start'),
            onPressed: () => _startReading(context, ref),
            icon: const Icon(Icons.menu_book_outlined),
            label: Text(
              readings.isEmpty ? Strings.startReading : Strings.reread,
            ),
          ),
          if (readings.isEmpty)
            OutlinedButton.icon(
              key: const ValueKey('reading-mark-as-read'),
              onPressed: () => _markAsRead(context, ref),
              icon: const Icon(Icons.check_circle_outline),
              label: const Text(Strings.markAsRead),
            ),
        ] else
          _InProgressReading(
            reading: activeReading,
            onUpdatePage: () => _updatePage(context, ref, activeReading),
            onFinish: () => _finishReading(context, ref, activeReading),
            onAbandon: () => _abandonReading(context, ref, activeReading),
          ),
        if (readings.isNotEmpty) ...[
          const SizedBox(height: 16),
          Text(
            Strings.readingHistory,
            style: Theme.of(context).textTheme.titleMedium,
          ),
          const SizedBox(height: 4),
          for (final item in readings)
            _ReadingHistoryItem(
              item: item,
              onEditRating: () => _editRating(context, ref, item.reading),
              onDelete: () => _deleteReading(context, ref, item.reading),
            ),
        ],
      ],
    );
  }

  Future<void> _startReading(BuildContext context, WidgetRef ref) async {
    final today = _calendarToday(ref.read(clockProvider)().toLocal());
    final startedOn = await showDialog<DateTime>(
      context: context,
      builder: (context) => _ReadingDateDialog(
        title: Strings.startReadingDialogTitle,
        dateLabel: Strings.startDate,
        initialDate: today,
        firstDate: DateTime(1),
        lastDate: today,
      ),
    );
    if (startedOn == null || !context.mounted) {
      return;
    }

    try {
      await ref.read(readingRepositoryProvider).startReading(workId, startedOn);
    } on Object catch (error) {
      if (context.mounted) {
        _showReadingError(context, error);
      }
    }
  }

  Future<void> _markAsRead(BuildContext context, WidgetRef ref) async {
    final today = _calendarToday(ref.read(clockProvider)().toLocal());
    final result = await showDialog<_MarkAsReadResult>(
      context: context,
      builder: (context) => _MarkAsReadDialog(today: today),
    );
    if (result == null || !context.mounted) {
      return;
    }

    try {
      await ref
          .read(readingRepositoryProvider)
          .markAsRead(
            workId,
            finishedOn: result.finishedOn,
            ratingHalfStars: result.ratingHalfStars,
          );
    } on Object catch (error) {
      if (context.mounted) {
        _showReadingError(context, error);
      }
    }
  }

  Future<void> _updatePage(
    BuildContext context,
    WidgetRef ref,
    ReadingWithProgress item,
  ) async {
    final page = await showDialog<int>(
      context: context,
      builder: (context) => _PageDialog(
        initialPage: item.latestProgress?.currentPage,
        pageCount: item.pageCount,
      ),
    );
    if (page == null || !context.mounted) {
      return;
    }

    try {
      await ref
          .read(readingRepositoryProvider)
          .recordProgress(item.reading.id, page);
    } on Object catch (error) {
      if (context.mounted) {
        _showReadingError(context, error);
      }
    }
  }

  Future<void> _finishReading(
    BuildContext context,
    WidgetRef ref,
    ReadingWithProgress item,
  ) async {
    final today = _calendarToday(ref.read(clockProvider)().toLocal());
    final result = await showDialog<_FinishReadingResult>(
      context: context,
      builder: (context) => _FinishReadingDialog(
        today: today,
        startedOn: item.reading.startedOn!,
      ),
    );
    if (result == null || !context.mounted) {
      return;
    }

    try {
      await ref
          .read(readingRepositoryProvider)
          .finishReading(
            item.reading.id,
            result.finishedOn,
            ratingHalfStars: result.ratingHalfStars,
          );
    } on Object catch (error) {
      if (context.mounted) {
        _showReadingError(context, error);
      }
    }
  }

  Future<void> _abandonReading(
    BuildContext context,
    WidgetRef ref,
    ReadingWithProgress item,
  ) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text(Strings.confirmAbandonTitle),
        content: const Text(Strings.confirmAbandon),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text(Strings.cancel),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text(Strings.abandonReading),
          ),
        ],
      ),
    );
    if (confirmed != true || !context.mounted) {
      return;
    }

    try {
      final today = _calendarToday(ref.read(clockProvider)().toLocal());
      await ref
          .read(readingRepositoryProvider)
          .abandonReading(item.reading.id, _toUtcCalendarDate(today));
    } on Object catch (error) {
      if (context.mounted) {
        _showReadingError(context, error);
      }
    }
  }

  Future<void> _editRating(
    BuildContext context,
    WidgetRef ref,
    Reading reading,
  ) async {
    final result = await showDialog<_RatingDialogResult>(
      context: context,
      builder: (context) =>
          _EditRatingDialog(initialRating: reading.ratingHalfStars),
    );
    if (result == null || !context.mounted) {
      return;
    }

    try {
      await ref
          .read(readingRepositoryProvider)
          .setRating(reading.id, result.ratingHalfStars);
    } on Object catch (error) {
      if (context.mounted) {
        _showReadingError(context, error);
      }
    }
  }

  Future<void> _deleteReading(
    BuildContext context,
    WidgetRef ref,
    Reading reading,
  ) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text(Strings.confirmDeleteReadingTitle),
        content: const Text(Strings.confirmDeleteReading),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text(Strings.cancel),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text(Strings.deleteReading),
          ),
        ],
      ),
    );
    if (confirmed != true || !context.mounted) {
      return;
    }

    try {
      await ref.read(readingRepositoryProvider).deleteReading(reading.id);
    } on Object catch (error) {
      if (context.mounted) {
        _showReadingError(context, error);
      }
    }
  }
}

class _InProgressReading extends StatelessWidget {
  const _InProgressReading({
    required this.reading,
    required this.onUpdatePage,
    required this.onFinish,
    required this.onAbandon,
  });

  final ReadingWithProgress reading;
  final VoidCallback onUpdatePage;
  final VoidCallback onFinish;
  final VoidCallback onAbandon;

  @override
  Widget build(BuildContext context) {
    final currentPage = reading.latestProgress?.currentPage;
    final pageCount = reading.pageCount;
    final knownPageCount = pageCount != null && pageCount > 0
        ? pageCount
        : null;
    final value = knownPageCount != null
        ? ((currentPage ?? 0) / knownPageCount).clamp(0, 1).toDouble()
        : null;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          Strings.readingInProgress,
          key: const ValueKey('reading-in-progress-status'),
        ),
        if (knownPageCount != null) ...[
          const SizedBox(height: 8),
          LinearProgressIndicator(value: value),
          const SizedBox(height: 4),
          Text(
            Strings.pageProgress(
              currentPage ?? 0,
              knownPageCount,
              (value! * 100).round(),
            ),
          ),
        ] else if (currentPage != null) ...[
          const SizedBox(height: 8),
          Text(Strings.pageOnly(currentPage)),
        ] else ...[
          const SizedBox(height: 8),
          const Text(Strings.noPageRecorded),
        ],
        const SizedBox(height: 8),
        Wrap(
          spacing: 8,
          runSpacing: 4,
          children: [
            OutlinedButton(
              key: const ValueKey('reading-update-page'),
              onPressed: onUpdatePage,
              child: const Text(Strings.updatePage),
            ),
            FilledButton(
              key: const ValueKey('reading-finish'),
              onPressed: onFinish,
              child: const Text(Strings.finishReading),
            ),
            TextButton(
              key: const ValueKey('reading-abandon'),
              onPressed: onAbandon,
              child: const Text(Strings.abandonReading),
            ),
          ],
        ),
      ],
    );
  }
}

class _ReadingHistoryItem extends StatelessWidget {
  const _ReadingHistoryItem({
    required this.item,
    required this.onEditRating,
    required this.onDelete,
  });

  final ReadingWithProgress item;
  final VoidCallback onEditRating;
  final VoidCallback onDelete;

  @override
  Widget build(BuildContext context) {
    final reading = item.reading;
    return Card(
      margin: const EdgeInsets.only(top: 8),
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Expanded(child: Text(_statusLabel(reading.status))),
                IconButton(
                  key: ValueKey('reading-delete-${reading.id}'),
                  tooltip: Strings.deleteReading,
                  onPressed: onDelete,
                  icon: const Icon(Icons.delete_outline),
                ),
              ],
            ),
            if (reading.startedOn != null)
              Text(
                '${Strings.readingStartedOn} : ${Strings.formatDate(reading.startedOn!)}',
              ),
            if (reading.status != ReadingStatus.inProgress)
              Text(
                '${Strings.readingFinishedOn} : ${Strings.formatPartialDate(reading.finishedOn)}',
              ),
            if (item.latestProgress != null)
              Text('${Strings.lastPage} : ${item.latestProgress!.currentPage}'),
            if (reading.ratingHalfStars != null)
              Text(Strings.ratingLabel(reading.ratingHalfStars!)),
            if (reading.status == ReadingStatus.finished)
              Align(
                alignment: Alignment.centerRight,
                child: TextButton(
                  key: ValueKey('reading-edit-rating-${reading.id}'),
                  onPressed: onEditRating,
                  child: const Text(Strings.editRating),
                ),
              ),
          ],
        ),
      ),
    );
  }
}

enum _MarkAsReadPrecision { unknown, year, month, day }

class _MarkAsReadResult {
  const _MarkAsReadResult(this.finishedOn, this.ratingHalfStars);

  final PartialDate? finishedOn;
  final int? ratingHalfStars;
}

class _MarkAsReadDialog extends StatefulWidget {
  const _MarkAsReadDialog({required this.today});

  final DateTime today;

  @override
  State<_MarkAsReadDialog> createState() => _MarkAsReadDialogState();
}

class _MarkAsReadDialogState extends State<_MarkAsReadDialog> {
  _MarkAsReadPrecision _precision = _MarkAsReadPrecision.unknown;
  late int _year = widget.today.year;
  late int _month = widget.today.month;
  late DateTime _day = widget.today;
  int? _ratingHalfStars;

  List<int> get _availableMonths => [
    for (var month = 1; month <= 12; month++)
      if (_year < widget.today.year || month <= widget.today.month) month,
  ];

  Future<void> _selectDay() async {
    final selected = await showDatePicker(
      context: context,
      initialDate: _day,
      firstDate: DateTime(1900),
      lastDate: widget.today,
      helpText: Strings.readingDatePickerHelp,
      cancelText: Strings.cancel,
      confirmText: Strings.confirm,
    );
    if (selected != null && mounted) {
      setState(() {
        _day = selected;
        _year = selected.year;
        _month = selected.month;
      });
    }
  }

  PartialDate? _finishedOn() => switch (_precision) {
    _MarkAsReadPrecision.unknown => null,
    _MarkAsReadPrecision.year => PartialDate(year: _year),
    _MarkAsReadPrecision.month => PartialDate(year: _year, month: _month),
    _MarkAsReadPrecision.day => PartialDate(
      year: _day.year,
      month: _day.month,
      day: _day.day,
    ),
  };

  @override
  Widget build(BuildContext context) {
    final years = [
      for (var year = widget.today.year; year >= 1900; year--) year,
    ];
    final months = _availableMonths;
    return AlertDialog(
      title: const Text(Strings.markAsRead),
      content: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            DropdownButtonFormField<_MarkAsReadPrecision>(
              key: const ValueKey('mark-read-precision'),
              initialValue: _precision,
              decoration: const InputDecoration(
                labelText: Strings.finishDatePrecision,
              ),
              items: [
                for (final precision in _MarkAsReadPrecision.values)
                  DropdownMenuItem(
                    value: precision,
                    child: Text(switch (precision) {
                      _MarkAsReadPrecision.unknown => Strings.unknownPrecision,
                      _MarkAsReadPrecision.year => Strings.yearPrecision,
                      _MarkAsReadPrecision.month => Strings.monthPrecision,
                      _MarkAsReadPrecision.day => Strings.dayPrecision,
                    }),
                  ),
              ],
              onChanged: (value) {
                if (value != null) {
                  setState(() {
                    _precision = value;
                  });
                }
              },
            ),
            if (_precision == _MarkAsReadPrecision.year ||
                _precision == _MarkAsReadPrecision.month)
              DropdownButtonFormField<int>(
                key: const ValueKey('mark-read-year'),
                initialValue: _year,
                decoration: const InputDecoration(labelText: Strings.year),
                items: [
                  for (final year in years)
                    DropdownMenuItem(value: year, child: Text('$year')),
                ],
                onChanged: (value) {
                  if (value != null) {
                    setState(() {
                      _year = value;
                      if (_year == widget.today.year &&
                          _month > widget.today.month) {
                        _month = widget.today.month;
                      }
                    });
                  }
                },
              ),
            if (_precision == _MarkAsReadPrecision.month)
              DropdownButtonFormField<int>(
                key: const ValueKey('mark-read-month'),
                initialValue: _month,
                decoration: const InputDecoration(labelText: Strings.month),
                items: [
                  for (final month in months)
                    DropdownMenuItem(
                      value: month,
                      child: Text(Strings.months[month - 1]),
                    ),
                ],
                onChanged: (value) {
                  if (value != null) {
                    setState(() {
                      _month = value;
                    });
                  }
                },
              ),
            if (_precision == _MarkAsReadPrecision.day)
              ListTile(
                key: const ValueKey('mark-read-day'),
                contentPadding: EdgeInsets.zero,
                title: const Text(Strings.dayPrecision),
                subtitle: Text(Strings.formatDate(_day)),
                onTap: _selectDay,
              ),
            const SizedBox(height: 8),
            const Text(Strings.optionalRating),
            HalfStarRatingSelector(
              ratingHalfStars: _ratingHalfStars,
              onChanged: (value) => setState(() {
                _ratingHalfStars = value;
              }),
              onClear: _ratingHalfStars == null
                  ? null
                  : () => setState(() {
                      _ratingHalfStars = null;
                    }),
            ),
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: const Text(Strings.cancel),
        ),
        FilledButton(
          onPressed: () => Navigator.pop(
            context,
            _MarkAsReadResult(_finishedOn(), _ratingHalfStars),
          ),
          child: const Text(Strings.confirm),
        ),
      ],
    );
  }
}

class _ReadingDateDialog extends StatefulWidget {
  const _ReadingDateDialog({
    required this.title,
    required this.dateLabel,
    required this.initialDate,
    required this.firstDate,
    required this.lastDate,
  });

  final String title;
  final String dateLabel;
  final DateTime initialDate;
  final DateTime firstDate;
  final DateTime lastDate;

  @override
  State<_ReadingDateDialog> createState() => _ReadingDateDialogState();
}

class _ReadingDateDialogState extends State<_ReadingDateDialog> {
  late DateTime _selectedDate = widget.initialDate;

  Future<void> _selectDate() async {
    final selected = await showDatePicker(
      context: context,
      initialDate: _selectedDate,
      firstDate: widget.firstDate,
      lastDate: widget.lastDate,
      helpText: Strings.readingDatePickerHelp,
      cancelText: Strings.cancel,
      confirmText: Strings.confirm,
    );
    if (selected != null && mounted) {
      setState(() {
        _selectedDate = selected;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: Text(widget.title),
      content: ListTile(
        contentPadding: EdgeInsets.zero,
        title: Text(widget.dateLabel),
        subtitle: Text(Strings.formatDate(_selectedDate)),
        onTap: _selectDate,
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: const Text(Strings.cancel),
        ),
        FilledButton(
          onPressed: () =>
              Navigator.pop(context, _toUtcCalendarDate(_selectedDate)),
          child: const Text(Strings.confirm),
        ),
      ],
    );
  }
}

class _PageDialog extends StatefulWidget {
  const _PageDialog({required this.initialPage, required this.pageCount});

  final int? initialPage;
  final int? pageCount;

  @override
  State<_PageDialog> createState() => _PageDialogState();
}

class _PageDialogState extends State<_PageDialog> {
  final _formKey = GlobalKey<FormState>();
  late final _controller = TextEditingController(
    text: widget.initialPage?.toString() ?? '',
  );

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  String? _validate(String? value) {
    final page = int.tryParse(value?.trim() ?? '');
    if (page == null || page < 0) {
      return Strings.pageNumberRequired;
    }
    if (widget.pageCount != null && page > widget.pageCount!) {
      return Strings.pageNumberTooHigh(widget.pageCount!);
    }
    return null;
  }

  void _save() {
    if (!_formKey.currentState!.validate()) {
      return;
    }
    Navigator.pop(context, int.parse(_controller.text.trim()));
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: const Text(Strings.updatePage),
      content: Form(
        key: _formKey,
        child: TextFormField(
          key: const ValueKey('reading-page-input'),
          controller: _controller,
          decoration: const InputDecoration(labelText: Strings.currentPage),
          keyboardType: const TextInputType.numberWithOptions(decimal: false),
          validator: _validate,
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: const Text(Strings.cancel),
        ),
        FilledButton(onPressed: _save, child: const Text(Strings.confirm)),
      ],
    );
  }
}

class _FinishReadingResult {
  const _FinishReadingResult(this.finishedOn, this.ratingHalfStars);

  final DateTime finishedOn;
  final int? ratingHalfStars;
}

class _FinishReadingDialog extends StatefulWidget {
  const _FinishReadingDialog({required this.today, required this.startedOn});

  final DateTime today;
  final DateTime startedOn;

  @override
  State<_FinishReadingDialog> createState() => _FinishReadingDialogState();
}

class _FinishReadingDialogState extends State<_FinishReadingDialog> {
  late DateTime _finishedOn = widget.today;
  int? _ratingHalfStars;

  Future<void> _selectDate() async {
    final selected = await showDatePicker(
      context: context,
      initialDate: _finishedOn,
      firstDate: _toLocalCalendarDate(widget.startedOn),
      lastDate: widget.today,
      helpText: Strings.readingDatePickerHelp,
      cancelText: Strings.cancel,
      confirmText: Strings.confirm,
    );
    if (selected != null && mounted) {
      setState(() {
        _finishedOn = selected;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: const Text(Strings.finishReadingDialogTitle),
      content: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            ListTile(
              contentPadding: EdgeInsets.zero,
              title: const Text(Strings.finishDate),
              subtitle: Text(Strings.formatDate(_finishedOn)),
              onTap: _selectDate,
            ),
            const SizedBox(height: 8),
            const Text(Strings.optionalRating),
            HalfStarRatingSelector(
              ratingHalfStars: _ratingHalfStars,
              onChanged: (value) => setState(() {
                _ratingHalfStars = value;
              }),
              onClear: _ratingHalfStars == null
                  ? null
                  : () => setState(() {
                      _ratingHalfStars = null;
                    }),
            ),
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: const Text(Strings.cancel),
        ),
        FilledButton(
          onPressed: () => Navigator.pop(
            context,
            _FinishReadingResult(
              _toUtcCalendarDate(_finishedOn),
              _ratingHalfStars,
            ),
          ),
          child: const Text(Strings.finishReading),
        ),
      ],
    );
  }
}

class _RatingDialogResult {
  const _RatingDialogResult(this.ratingHalfStars);

  final int? ratingHalfStars;
}

class _EditRatingDialog extends StatefulWidget {
  const _EditRatingDialog({required this.initialRating});

  final int? initialRating;

  @override
  State<_EditRatingDialog> createState() => _EditRatingDialogState();
}

class _EditRatingDialogState extends State<_EditRatingDialog> {
  late int? _ratingHalfStars = widget.initialRating;

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: const Text(Strings.editRating),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(Strings.optionalRating),
          HalfStarRatingSelector(
            ratingHalfStars: _ratingHalfStars,
            onChanged: (value) => setState(() {
              _ratingHalfStars = value;
            }),
            onClear: _ratingHalfStars == null
                ? null
                : () => setState(() {
                    _ratingHalfStars = null;
                  }),
          ),
        ],
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: const Text(Strings.cancel),
        ),
        FilledButton(
          onPressed: () =>
              Navigator.pop(context, _RatingDialogResult(_ratingHalfStars)),
          child: const Text(Strings.saveRating),
        ),
      ],
    );
  }
}

List<ReadingWithProgress> _newestFirst(List<ReadingWithProgress> readings) {
  return [...readings]..sort(
    (left, right) => compareReadingsNewestFirst(left.reading, right.reading),
  );
}

String _statusLabel(ReadingStatus status) => switch (status) {
  ReadingStatus.inProgress => Strings.readingInProgress,
  ReadingStatus.finished => Strings.readingFinished,
  ReadingStatus.abandoned => Strings.readingAbandoned,
};

DateTime _calendarToday(DateTime now) => DateTime(now.year, now.month, now.day);

DateTime _toLocalCalendarDate(DateTime date) =>
    DateTime(date.year, date.month, date.day);

DateTime _toUtcCalendarDate(DateTime date) =>
    DateTime.utc(date.year, date.month, date.day);

void _showReadingError(BuildContext context, Object error) {
  final message = switch (error) {
    ReadingDateInFutureException() => Strings.readingDateInFuture,
    InvalidReadingDateRangeException() => Strings.readingDateBeforeStart,
    ReadingAlreadyInProgressException() => Strings.readingAlreadyInProgress,
    InvalidReadingPageException() => Strings.invalidReadingPage,
    ReadingNotFoundException() => Strings.readingNotFound,
    _ => Strings.readingOperationFailed,
  };
  ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(message)));
}
