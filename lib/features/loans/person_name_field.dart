import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/providers.dart';
import '../../core/strings.dart';

class PersonNameField extends ConsumerWidget {
  const PersonNameField({
    required this.label,
    required this.onChanged,
    required this.validator,
    this.initialValue = '',
    this.fieldKey,
    super.key,
  });

  final String label;
  final String initialValue;
  final ValueChanged<String> onChanged;
  final FormFieldValidator<String> validator;
  final Key? fieldKey;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final suggestions = ref.watch(previousPersonNamesProvider);
    final names = suggestions.asData?.value ?? const <String>[];
    return Autocomplete<String>(
      initialValue: TextEditingValue(text: initialValue),
      optionsBuilder: (value) {
        final query = value.text.trim().toLowerCase();
        return names.where(
          (name) => query.isEmpty || name.toLowerCase().contains(query),
        );
      },
      onSelected: onChanged,
      fieldViewBuilder: (context, textController, focusNode, onFieldSubmitted) {
        return TextFormField(
          key: fieldKey,
          controller: textController,
          focusNode: focusNode,
          decoration: InputDecoration(
            labelText: label,
            helperText: suggestions.hasError
                ? Strings.loanSuggestionsUnavailable
                : null,
          ),
          validator: validator,
          onChanged: onChanged,
          onFieldSubmitted: (_) => onFieldSubmitted(),
        );
      },
    );
  }
}
