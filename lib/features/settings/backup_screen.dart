import 'dart:convert';
import 'dart:developer' as developer;

import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/app_info.dart';
import '../../core/providers.dart';
import '../../core/strings.dart';
import '../../data/backup/backup_service.dart';
import '../../domain/backup/backup_file_gateway.dart';
import '../../domain/backup/backup_models.dart';
import '../../domain/models/work.dart';
import '../../domain/backup/safety_backup_store.dart';

class BackupScreen extends ConsumerStatefulWidget {
  const BackupScreen({super.key});

  @override
  ConsumerState<BackupScreen> createState() => _BackupScreenState();
}

class _BackupScreenState extends ConsumerState<BackupScreen> {
  bool _busy = false;
  BackupPreview? _preview;
  _BackupDiagnostic? _diagnostic;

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

    setState(() {
      _busy = true;
      _diagnostic = null;
    });
    try {
      late final BackupService service;
      late final String json;
      try {
        service = ref.read(backupServiceProvider);
        json = await service.exportJson(appVersion: appVersion);
      } catch (error, stackTrace) {
        _reportFailure(_BackupFailureStage.generation, error, stackTrace);
        return;
      }

      late final BackupPreview preview;
      try {
        preview = service.inspect(json);
      } catch (error, stackTrace) {
        _reportFailure(_BackupFailureStage.validation, error, stackTrace);
        return;
      }

      late final BackupFileSaveResult result;
      try {
        result = await ref
            .read(backupFileGatewayProvider)
            .saveFile(
              suggestedName: Strings.backupSuggestedName(
                ref.read(clockProvider)().toLocal(),
              ),
              bytes: Uint8List.fromList(utf8.encode(json)),
            );
      } catch (error, stackTrace) {
        _reportFailure(_BackupFailureStage.fileSave, error, stackTrace);
        return;
      }
      if (!mounted || result == BackupFileSaveResult.cancelled) return;
      _showMessage(
        Strings.backupExportSuccess(preview.rowCounts['works'] ?? 0),
      );
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _verifyFile() async {
    if (_busy) return;
    setState(() {
      _busy = true;
      _diagnostic = null;
    });
    try {
      late final Uint8List? bytes;
      try {
        bytes = await ref.read(backupFileGatewayProvider).pickBackupFile();
      } catch (error, stackTrace) {
        _reportFailure(_BackupFailureStage.fileRead, error, stackTrace);
        return;
      }
      if (bytes == null || !mounted) return;

      late final String json;
      try {
        json = utf8.decode(bytes);
      } catch (error, stackTrace) {
        _reportFailure(_BackupFailureStage.validation, error, stackTrace);
        return;
      }

      late final BackupPreview preview;
      try {
        preview = ref.read(backupServiceProvider).inspect(json);
      } catch (error, stackTrace) {
        _reportFailure(_BackupFailureStage.validation, error, stackTrace);
        return;
      }
      setState(() => _preview = preview);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _restoreFile() async {
    if (_busy) return;
    await _runRestore(() async {
      final bytes = await ref.read(backupFileGatewayProvider).pickBackupFile();
      return bytes == null ? null : utf8.decode(bytes);
    }, fromSafetyBackup: false);
  }

  Future<void> _restoreSafetyBackup(SafetyBackupInfo backup) async {
    if (_busy) return;
    await _runRestore(
      () => ref.read(safetyBackupStoreProvider).readBackup(backup.id),
      fromSafetyBackup: true,
    );
  }

  Future<void> _runRestore(
    Future<String?> Function() loadJson, {
    required bool fromSafetyBackup,
  }) async {
    setState(() {
      _busy = true;
      _diagnostic = null;
    });
    late final String? json;
    try {
      json = await loadJson();
    } catch (error, stackTrace) {
      final stage = fromSafetyBackup
          ? _BackupFailureStage.safetyBackupRead
          : error is BackupException &&
                error.kind == BackupErrorKind.invalidJson
          ? _BackupFailureStage.validation
          : error is FormatException
          ? _BackupFailureStage.validation
          : _BackupFailureStage.fileRead;
      _reportFailure(stage, error, stackTrace);
      if (mounted) setState(() => _busy = false);
      return;
    }
    if (json == null || !mounted) {
      if (mounted) setState(() => _busy = false);
      return;
    }

    late final BackupService service;
    late final BackupPreview preview;
    try {
      service = ref.read(backupServiceProvider);
      preview = service.inspect(json);
    } catch (error, stackTrace) {
      _reportFailure(_BackupFailureStage.validation, error, stackTrace);
      if (mounted) setState(() => _busy = false);
      return;
    }
    setState(() => _preview = preview);

    late final List<Work> currentWorks;
    try {
      currentWorks = await ref.read(workRepositoryProvider).searchWorks('');
    } catch (error, stackTrace) {
      _reportFailure(
        _BackupFailureStage.replacementPreparation,
        error,
        stackTrace,
      );
      if (mounted) setState(() => _busy = false);
      return;
    }
    if (!mounted) return;
    setState(() => _busy = false);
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
    setState(() => _busy = true);

    try {
      late final String currentJson;
      try {
        currentJson = await service.exportJson(appVersion: appVersion);
      } catch (error, stackTrace) {
        _reportFailure(_BackupFailureStage.generation, error, stackTrace);
        return;
      }
      try {
        await ref.read(safetyBackupStoreProvider).saveBackup(currentJson);
      } catch (error, stackTrace) {
        _reportFailure(_BackupFailureStage.safetyBackup, error, stackTrace);
        return;
      }

      late final BackupRestoreResult restoreResult;
      try {
        restoreResult = await service.restoreReplacingAll(json);
      } catch (error, stackTrace) {
        _reportFailure(_BackupFailureStage.replacement, error, stackTrace);
        return;
      }
      ref.invalidate(safetyBackupsProvider);
      ref.read(libraryQueryProvider.notifier).reset();
      if (!mounted) return;
      final messenger = ScaffoldMessenger.of(context);
      context.go('/library');
      messenger
        ..hideCurrentSnackBar()
        ..showSnackBar(
          SnackBar(
            content: Text(
              restoreResult.networkWasEnabled
                  ? Strings.backupRestoreSuccessNetworkDisabled
                  : Strings.backupRestoreSuccess,
            ),
          ),
        );
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  void _reportFailure(
    _BackupFailureStage stage,
    Object error,
    StackTrace stackTrace,
  ) {
    _logFailure(error, stackTrace, stage: stage);
    if (!mounted) return;
    setState(() {
      _diagnostic = _BackupDiagnostic(
        message: _failureMessage(stage),
        additionalMessage: _additionalFailureMessage(stage, error),
        error: error,
      );
      if (stage == _BackupFailureStage.fileRead ||
          stage == _BackupFailureStage.validation ||
          stage == _BackupFailureStage.safetyBackupRead) {
        _preview = null;
      }
    });
  }

  String _failureMessage(_BackupFailureStage stage) => switch (stage) {
    _BackupFailureStage.generation => Strings.backupExportGenerationFailed,
    _BackupFailureStage.fileSave => Strings.backupFileSaveFailed,
    _BackupFailureStage.fileRead => Strings.backupFileReadFailed,
    _BackupFailureStage.validation => Strings.backupValidationFailed,
    _BackupFailureStage.safetyBackupRead =>
      Strings.backupSafetyBackupReadFailed,
    _BackupFailureStage.safetyBackup => Strings.backupSafetySaveFailed,
    _BackupFailureStage.replacementPreparation =>
      Strings.backupReplacementPreparationFailed,
    _BackupFailureStage.replacement => Strings.backupReplacementFailed,
    _BackupFailureStage.safetyBackupList => Strings.backupSafetyListFailed,
    _BackupFailureStage.copy => Strings.backupCopyDetailsFailed,
  };

  String? _additionalFailureMessage(_BackupFailureStage stage, Object error) {
    if (stage != _BackupFailureStage.validation) {
      return null;
    }
    if (error is FormatException) return Strings.backupInvalidJson;
    if (error is! BackupException) return null;
    return switch (error.kind) {
      BackupErrorKind.invalidJson => Strings.backupInvalidJson,
      BackupErrorKind.unknownFormat => Strings.backupUnknownFormat,
      BackupErrorKind.newerFormatVersion => Strings.backupNewerVersion,
      BackupErrorKind.tooLarge => Strings.backupTooLarge,
      BackupErrorKind.validation when error.problems.isNotEmpty => null,
      BackupErrorKind.validation => Strings.backupInvalidFile,
      BackupErrorKind.restoreFailed => Strings.backupRestoreFailed,
    };
  }

  void _logFailure(
    Object error,
    StackTrace stackTrace, {
    required _BackupFailureStage stage,
  }) {
    developer.log(
      'Étape ${_failureMessage(stage)}\n${_formatErrorChain(error)}',
      name: 'bookshelf.backup',
      error: _formatErrorChain(error),
      stackTrace: _failureStackTrace(error, stackTrace),
    );
  }

  Future<void> _copyDetails(_BackupDiagnostic diagnostic) async {
    try {
      await Clipboard.setData(
        ClipboardData(text: _formatErrorChain(diagnostic.error)),
      );
      if (mounted) _showMessage(Strings.backupDetailsCopied);
    } catch (error, stackTrace) {
      _reportFailure(_BackupFailureStage.copy, error, stackTrace);
    }
  }

  void _showMessage(String message) {
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(message)));
  }

  @override
  Widget build(BuildContext context) {
    ref.listen(safetyBackupsProvider, (previous, next) {
      if (next case AsyncError(:final error, :final stackTrace)) {
        _logFailure(
          error,
          stackTrace,
          stage: _BackupFailureStage.safetyBackupList,
        );
      }
    });
    final backups = ref.watch(safetyBackupsProvider);
    return Scaffold(
      appBar: AppBar(title: const Text(Strings.backupTitle)),
      body: Stack(
        children: [
          ListView(
            padding: const EdgeInsets.all(16),
            children: [
              if (_diagnostic case final diagnostic?) ...[
                _BackupDiagnosticPanel(
                  diagnostic: diagnostic,
                  onCopy: _copyDetails,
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
                error: (error, stackTrace) => _BackupDiagnosticPanel(
                  diagnostic: _BackupDiagnostic(
                    message: Strings.backupSafetyListFailed,
                    error: error,
                  ),
                  onCopy: _copyDetails,
                ),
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

enum _BackupFailureStage {
  generation,
  fileSave,
  fileRead,
  validation,
  safetyBackupRead,
  safetyBackup,
  replacementPreparation,
  replacement,
  safetyBackupList,
  copy,
}

class _BackupDiagnostic {
  const _BackupDiagnostic({
    required this.message,
    required this.error,
    this.additionalMessage,
  });

  final String message;
  final String? additionalMessage;
  final Object error;
}

class _BackupDiagnosticPanel extends StatelessWidget {
  const _BackupDiagnosticPanel({
    required this.diagnostic,
    required this.onCopy,
  });

  final _BackupDiagnostic diagnostic;
  final Future<void> Function(_BackupDiagnostic) onCopy;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      liveRegion: true,
      child: Card(
        color: Theme.of(context).colorScheme.errorContainer,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 16, 16, 0),
              child: Text(diagnostic.message),
            ),
            if (diagnostic.additionalMessage case final message?)
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 8, 16, 0),
                child: SelectableText(message),
              ),
            ExpansionTile(
              title: const Text(Strings.backupTechnicalDetails),
              childrenPadding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
              children: [
                SelectableText(_formatErrorChain(diagnostic.error)),
                Align(
                  alignment: AlignmentDirectional.centerEnd,
                  child: TextButton.icon(
                    onPressed: () {
                      onCopy(diagnostic);
                    },
                    icon: const Icon(Icons.copy),
                    label: const Text(Strings.backupCopyDetails),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

String _formatErrorChain(Object error) {
  final errors = <String>[];
  Object current = error;
  for (var depth = 0; depth < 8; depth++) {
    errors.add('${current.runtimeType}: ${_safeErrorMessage(current)}');
    final cause = switch (current) {
      BackupException(:final cause) => cause,
      BackupFileGatewayException(:final cause) => cause,
      _ => null,
    };
    if (cause == null || identical(cause, current)) break;
    current = cause;
  }
  return errors.join('\nCause: ');
}

String _safeErrorMessage(Object error) => switch (error) {
  FormatException(:final message) => message,
  BackupException(:final message) => message,
  _ => error.toString(),
};

StackTrace _failureStackTrace(Object error, StackTrace fallback) {
  if (error is BackupFileGatewayException) return error.stackTrace;
  if (error is BackupException && error.stackTrace != null) {
    return error.stackTrace!;
  }
  return fallback;
}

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
