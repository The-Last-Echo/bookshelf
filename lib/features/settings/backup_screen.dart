import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/app_info.dart';
import '../../core/providers.dart';
import '../../core/strings.dart';
import '../../domain/backup/backup_file_gateway.dart';
import '../../domain/backup/backup_models.dart';
import '../../domain/backup/safety_backup_store.dart';

class BackupScreen extends ConsumerStatefulWidget {
  const BackupScreen({super.key});

  @override
  ConsumerState<BackupScreen> createState() => _BackupScreenState();
}

class _BackupScreenState extends ConsumerState<BackupScreen> {
  bool _busy = false;
  BackupPreview? _preview;
  String? _previewError;

  Future<void> _export() async {
    if (_busy) return;
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text(Strings.backupExportWarningTitle),
        content: const Text(Strings.backupExportWarning),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text(Strings.cancel),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text(Strings.backupExport),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;

    setState(() => _busy = true);
    try {
      final service = ref.read(backupServiceProvider);
      final json = await service.exportJson(appVersion: appVersion);
      final preview = service.inspect(json);
      final result = await ref
          .read(backupFileGatewayProvider)
          .saveFile(
            suggestedName: Strings.backupSuggestedName(
              ref.read(clockProvider)().toLocal(),
            ),
            bytes: Uint8List.fromList(utf8.encode(json)),
          );
      if (!mounted || result == BackupFileSaveResult.cancelled) return;
      _showMessage(
        Strings.backupExportSuccess(preview.rowCounts['works'] ?? 0),
      );
    } catch (error) {
      if (mounted) _showError(error, operation: _BackupOperation.export);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _verifyFile() async {
    if (_busy) return;
    setState(() {
      _busy = true;
      _previewError = null;
    });
    try {
      final bytes = await ref.read(backupFileGatewayProvider).pickBackupFile();
      if (bytes == null || !mounted) return;
      final preview = ref
          .read(backupServiceProvider)
          .inspect(utf8.decode(bytes));
      setState(() => _preview = preview);
    } catch (error) {
      if (mounted) {
        setState(() {
          _preview = null;
          _previewError = _messageFor(
            error,
            operation: _BackupOperation.inspect,
          );
        });
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _restoreFile() async {
    if (_busy) return;
    await _runRestore(() async {
      final bytes = await ref.read(backupFileGatewayProvider).pickBackupFile();
      if (bytes == null) return null;
      return utf8.decode(bytes);
    });
  }

  Future<void> _restoreSafetyBackup(SafetyBackupInfo backup) async {
    if (_busy) return;
    await _runRestore(
      () => ref.read(safetyBackupStoreProvider).readBackup(backup.id),
    );
  }

  Future<void> _runRestore(Future<String?> Function() loadJson) async {
    setState(() {
      _busy = true;
      _previewError = null;
    });
    try {
      final json = await loadJson();
      if (json == null || !mounted) return;
      final service = ref.read(backupServiceProvider);
      final preview = service.inspect(json);
      setState(() => _preview = preview);
      final currentWorks = await ref
          .read(workRepositoryProvider)
          .searchWorks('');
      if (!mounted) return;
      final confirmed = await showDialog<bool>(
        context: context,
        builder: (context) => AlertDialog(
          title: const Text(Strings.backupConfirmTitle),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                _BackupPreviewContent(preview: preview),
                const SizedBox(height: 16),
                Text(
                  Strings.backupConfirmMessage(
                    currentWorks.length,
                    preview.rowCounts['works'] ?? 0,
                  ),
                ),
              ],
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context, false),
              child: const Text(Strings.cancel),
            ),
            FilledButton(
              onPressed: () => Navigator.pop(context, true),
              child: const Text(Strings.backupReplace),
            ),
          ],
        ),
      );
      if (confirmed != true || !mounted) return;

      try {
        final currentJson = await service.exportJson(appVersion: appVersion);
        await ref.read(safetyBackupStoreProvider).saveBackup(currentJson);
      } catch (_) {
        if (mounted) _showError(null, operation: _BackupOperation.safetySave);
        return;
      }

      await service.restoreReplacingAll(json);
      ref.invalidate(safetyBackupsProvider);
      ref.read(libraryQueryProvider.notifier).reset();
      if (!mounted) return;
      final messenger = ScaffoldMessenger.of(context);
      context.go('/library');
      messenger
        ..hideCurrentSnackBar()
        ..showSnackBar(
          const SnackBar(content: Text(Strings.backupRestoreSuccess)),
        );
    } catch (error) {
      if (mounted) {
        setState(() {
          _previewError = _messageFor(
            error,
            operation: _BackupOperation.inspect,
          );
        });
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  void _showError(Object? error, {required _BackupOperation operation}) {
    _showMessage(_messageFor(error, operation: operation));
  }

  String _messageFor(Object? error, {required _BackupOperation operation}) {
    if (operation == _BackupOperation.export) return Strings.backupExportFailed;
    if (operation == _BackupOperation.safetySave) {
      return Strings.backupSafetySaveFailed;
    }
    if (error is BackupException) {
      return switch (error.kind) {
        BackupErrorKind.newerFormatVersion => Strings.backupNewerVersion,
        BackupErrorKind.invalidJson => Strings.backupInvalidJson,
        BackupErrorKind.unknownFormat => Strings.backupUnknownFormat,
        BackupErrorKind.tooLarge => Strings.backupTooLarge,
        BackupErrorKind.validation when error.problems.isNotEmpty =>
          '${Strings.backupInvalidFile}\n'
              '${error.problems.map((problem) => '• $problem').join('\n')}',
        BackupErrorKind.validation => Strings.backupInvalidFile,
        BackupErrorKind.restoreFailed => Strings.backupRestoreFailed,
      };
    }
    return operation == _BackupOperation.inspect
        ? Strings.backupInspectFailed
        : Strings.backupRestoreFailed;
  }

  void _showMessage(String message) {
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(message)));
  }

  @override
  Widget build(BuildContext context) {
    final backups = ref.watch(safetyBackupsProvider);
    return Scaffold(
      appBar: AppBar(title: const Text(Strings.backupTitle)),
      body: Stack(
        children: [
          ListView(
            padding: const EdgeInsets.all(16),
            children: [
              if (_previewError case final error?) ...[
                Semantics(
                  liveRegion: true,
                  child: Card(
                    color: Theme.of(context).colorScheme.errorContainer,
                    child: Padding(
                      padding: const EdgeInsets.all(16),
                      child: SelectableText(error),
                    ),
                  ),
                ),
                const SizedBox(height: 8),
              ],
              _BackupAction(
                icon: Icons.upload_file,
                label: Strings.backupExport,
                onPressed: _busy ? null : _export,
              ),
              _BackupAction(
                icon: Icons.fact_check_outlined,
                label: Strings.backupVerify,
                onPressed: _busy ? null : _verifyFile,
              ),
              _BackupAction(
                icon: Icons.settings_backup_restore,
                label: Strings.backupRestore,
                onPressed: _busy ? null : _restoreFile,
              ),
              if (_preview case final preview?) ...[
                const SizedBox(height: 16),
                Card(
                  child: Padding(
                    padding: const EdgeInsets.all(16),
                    child: _BackupPreviewContent(preview: preview),
                  ),
                ),
              ],
              const SizedBox(height: 24),
              Text(
                Strings.backupSafetyList,
                style: Theme.of(context).textTheme.titleLarge,
              ),
              const SizedBox(height: 8),
              backups.when(
                loading: () => const Center(
                  child: Padding(
                    padding: EdgeInsets.all(16),
                    child: CircularProgressIndicator(),
                  ),
                ),
                error: (error, stackTrace) =>
                    const Text(Strings.backupSafetyListFailed),
                data: (items) => items.isEmpty
                    ? const Text(Strings.backupNoSafetyBackups)
                    : Column(
                        children: [
                          for (final backup in items)
                            ListTile(
                              contentPadding: EdgeInsets.zero,
                              title: Text(
                                '${Strings.backupDateLabel} '
                                '${Strings.formatDate(backup.createdAt.toLocal())}',
                              ),
                              subtitle: Text(
                                Strings.libraryBookCount(backup.workCount),
                              ),
                              trailing: TextButton(
                                onPressed: _busy
                                    ? null
                                    : () => _restoreSafetyBackup(backup),
                                child: const Text(Strings.backupSafetyRestore),
                              ),
                            ),
                        ],
                      ),
              ),
            ],
          ),
          if (_busy)
            Positioned.fill(
              child: ColoredBox(
                color: Theme.of(context).colorScheme.scrim.withAlpha(96),
                child: Center(
                  child: Semantics(
                    label: Strings.backupOperationInProgress,
                    liveRegion: true,
                    child: const CircularProgressIndicator(),
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}

enum _BackupOperation { export, inspect, safetySave }

class _BackupAction extends StatelessWidget {
  const _BackupAction({
    required this.icon,
    required this.label,
    required this.onPressed,
  });

  final IconData icon;
  final String label;
  final VoidCallback? onPressed;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: OutlinedButton.icon(
        icon: Icon(icon),
        label: Text(label),
        onPressed: onPressed,
      ),
    );
  }
}

class _BackupPreviewContent extends StatelessWidget {
  const _BackupPreviewContent({required this.preview});

  final BackupPreview preview;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(
          Strings.backupPreviewTitle,
          style: Theme.of(context).textTheme.titleMedium,
        ),
        const SizedBox(height: 8),
        Text(
          '${Strings.backupExportedAt} : '
          '${Strings.formatDate(preview.exportedAt.toLocal())}',
        ),
        Text('${Strings.backupAppVersion} : ${preview.appVersion}'),
        Text('${Strings.backupFormatVersion} : ${preview.formatVersion}'),
        _countLine(Strings.backupWorks, 'works'),
        _countLine(Strings.backupCopies, 'copies'),
        _countLine(Strings.backupReadings, 'readings'),
        _countLine(Strings.backupLoans, 'loans'),
        _countLine(Strings.backupCollections, 'collections'),
        if (preview.warnings.isNotEmpty) ...[
          const SizedBox(height: 8),
          Text(
            '${Strings.backupWarnings} :\n'
            '${preview.warnings.map((warning) => '• $warning').join('\n')}',
          ),
        ],
      ],
    );
  }

  Widget _countLine(String label, String key) =>
      Text('$label : ${preview.rowCounts[key] ?? 0}');
}
