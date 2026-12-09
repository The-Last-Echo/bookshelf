import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/providers.dart';
import '../../core/strings.dart';

class SettingsScreen extends ConsumerWidget {
  const SettingsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final enabled =
        ref.watch(settingsProvider).value?['online_lookup_enabled'] ?? false;
    return Scaffold(
      appBar: AppBar(title: const Text(Strings.settings)),
      body: ListView(
        children: [
          ListTile(
            leading: const Icon(Icons.backup_outlined),
            title: const Text(Strings.backupTitle),
            subtitle: const Text(Strings.backupSettingsDescription),
            trailing: const Icon(Icons.chevron_right),
            onTap: () => context.push('/settings/backup'),
          ),
          ListTile(
            leading: const Icon(Icons.language),
            title: const Text(Strings.onlineSourcesTitle),
            subtitle: Text(
              enabled
                  ? Strings.onlineSourcesEnabled
                  : Strings.onlineSourcesDisabled,
            ),
            trailing: const Icon(Icons.chevron_right),
            onTap: () => context.push('/settings/online-sources'),
          ),
        ],
      ),
    );
  }
}
