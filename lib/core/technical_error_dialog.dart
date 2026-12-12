import 'package:material_ui/material_ui.dart';

import 'strings.dart';

Future<void> showTechnicalErrorDialog(
  BuildContext context, {
  required String message,
  required Object error,
}) {
  return showDialog<void>(
    context: context,
    builder: (context) => AlertDialog(
      content: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(message),
          ExpansionTile(
            title: const Text(Strings.backupTechnicalDetails),
            tilePadding: EdgeInsets.zero,
            children: [SelectableText(error.toString())],
          ),
        ],
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: const Text(Strings.confirm),
        ),
      ],
    ),
  );
}
