import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/providers.dart';
import '../../core/strings.dart';

class OnlineSourcesScreen extends ConsumerWidget {
  const OnlineSourcesScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final settings =
        ref.watch(settingsProvider).value ?? const <String, bool>{};
    final enabled = settings['online_lookup_enabled'] ?? false;
    final repository = ref.read(settingsRepositoryProvider);
    return Scaffold(
      appBar: AppBar(title: const Text(Strings.onlineSourcesTitle)),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          const Text(Strings.onlinePrivacyExplanation),
          SwitchListTile(
            title: const Text(Strings.onlineLookupEnabled),
            value: enabled,
            onChanged: (value) =>
                repository.setBool('online_lookup_enabled', value),
          ),
          SwitchListTile(
            title: const Text(Strings.openLibrary),
            subtitle: const Text(Strings.openLibraryDescription),
            value: settings['source_open_library_enabled'] ?? true,
            onChanged: enabled
                ? (value) =>
                      repository.setBool('source_open_library_enabled', value)
                : null,
          ),
          SwitchListTile(
            title: const Text(Strings.bnf),
            subtitle: const Text(Strings.bnfDescription),
            value: settings['source_bnf_enabled'] ?? true,
            onChanged: enabled
                ? (value) => repository.setBool('source_bnf_enabled', value)
                : null,
          ),
        ],
      ),
    );
  }
}
