import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/providers.dart';
import '../../core/strings.dart';
import '../../domain/models/appearance.dart';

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
          ref
              .watch(appearanceProvider)
              .when(
                data: (appearance) => Padding(
                  padding: const EdgeInsets.all(16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        Strings.appearanceTitle,
                        style: Theme.of(context).textTheme.titleMedium,
                      ),
                      const SizedBox(height: 8),
                      SegmentedButton<Appearance>(
                        segments: const [
                          ButtonSegment(
                            value: Appearance.system,
                            label: Text(Strings.appearanceSystem),
                          ),
                          ButtonSegment(
                            value: Appearance.light,
                            label: Text(Strings.appearanceLight),
                          ),
                          ButtonSegment(
                            value: Appearance.dark,
                            label: Text(Strings.appearanceDark),
                          ),
                        ],
                        selected: {appearance},
                        onSelectionChanged: (selected) => ref
                            .read(appearanceSettingsRepositoryProvider)
                            .setAppearance(selected.single),
                      ),
                    ],
                  ),
                ),
                loading: () => const Padding(
                  padding: EdgeInsets.all(16),
                  child: LinearProgressIndicator(),
                ),
                error: (error, stackTrace) => Padding(
                  padding: const EdgeInsets.all(16),
                  child: Text('Impossible de charger l’apparence : $error'),
                ),
              ),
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
