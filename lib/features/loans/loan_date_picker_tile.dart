import 'package:material_ui/material_ui.dart';

import '../../core/strings.dart';

class LoanDatePickerTile extends StatelessWidget {
  const LoanDatePickerTile({
    required this.label,
    required this.date,
    required this.onTap,
    this.emptyLabel,
    this.onClear,
    this.errorMessage,
    super.key,
  });

  final String label;
  final DateTime? date;
  final String? emptyLabel;
  final VoidCallback onTap;
  final VoidCallback? onClear;
  final String? errorMessage;

  @override
  Widget build(BuildContext context) {
    final dateText = date == null
        ? (emptyLabel ?? Strings.unknownDate)
        : Strings.formatDate(date!);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        ListTile(
          contentPadding: EdgeInsets.zero,
          title: Text(label),
          subtitle: Text(dateText),
          trailing: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              if (onClear != null)
                IconButton(
                  tooltip: Strings.clearLoanDueDate,
                  onPressed: onClear,
                  icon: const Icon(Icons.clear),
                ),
              const Icon(Icons.calendar_today),
            ],
          ),
          onTap: onTap,
        ),
        if (errorMessage != null)
          Padding(
            padding: const EdgeInsets.only(bottom: 8),
            child: Text(
              errorMessage!,
              style: TextStyle(color: Theme.of(context).colorScheme.error),
            ),
          ),
      ],
    );
  }
}

DateTime localLoanDate(DateTime date) =>
    DateTime(date.year, date.month, date.day);
