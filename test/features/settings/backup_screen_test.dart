import 'dart:convert';
import 'dart:typed_data';

import 'package:bookshelf/core/app_info.dart';
import 'package:bookshelf/core/providers.dart';
import 'package:bookshelf/core/strings.dart';
import 'package:bookshelf/data/backup/backup_service.dart';
import 'package:bookshelf/data/database/app_database.dart';
import 'package:bookshelf/domain/backup/backup_file_gateway.dart';
import 'package:bookshelf/domain/backup/backup_models.dart';
import 'package:bookshelf/domain/backup/safety_backup_store.dart';
import 'package:bookshelf/main.dart';
import 'package:drift/drift.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  var fixedNow = DateTime(2026, 3, 4, 12);
  late AppDatabase database;
  late _TestBackupService backupService;
  late _FakeGateway gateway;
  late _FakeSafetyStore safetyStore;

  setUp(() {
    fixedNow = DateTime(2026, 3, 4, 12);
    database = AppDatabase.forTesting();
    backupService = _TestBackupService(database, () => fixedNow);
    gateway = _FakeGateway();
    safetyStore = _FakeSafetyStore();
  });

  tearDown(() async {
    await database.close();
  });

  Future<void> openBackupScreen(WidgetTester tester) async {
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          appDatabaseProvider.overrideWithValue(database),
          backupServiceProvider.overrideWithValue(backupService),
          backupFileGatewayProvider.overrideWithValue(gateway),
          safetyBackupStoreProvider.overrideWithValue(safetyStore),
          clockProvider.overrideWithValue(() => fixedNow),
        ],
        child: const BookshelfApp(),
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text(Strings.settings));
    await tester.pumpAndSettle();
    await tester.tap(find.text(Strings.backupSettingsDescription));
    await tester.pumpAndSettle();
  }

  Future<String> makeBackup(String title) async {
    final root = jsonDecode(
      await BackupService(
        database,
        clock: () => fixedNow,
      ).exportJson(appVersion: appVersion),
    ) as Map<String, dynamic>;
    final tables = (root['tables'] as List).cast<Map<String, dynamic>>();
    final works = tables.singleWhere((table) => table['name'] == 'works');
    works['rows'] = [
      {
        'id': 'incoming-work',
        'created_at': '2026-03-04T00:00:00Z',
        'updated_at': '2026-03-04T00:00:00Z',
        'deleted_at': null,
        'title': title,
        'summary': null,
        'is_favorite': false,
      },
    ];
    return jsonEncode(root);
  }

  Future<void> approveReplacement(WidgetTester tester) async {
    await tester.tap(find.text(Strings.backupReplace));
    await tester.pumpAndSettle();
  }

  Future<void> expectDiagnostic(
    WidgetTester tester, {
    required String message,
    required String exceptionType,
    required String exceptionMessage,
  }) async {
    expect(find.text(message), findsOneWidget);
    expect(find.text('Détails techniques'), findsOneWidget);
    await tester.tap(find.text('Détails techniques'));
    await tester.pumpAndSettle();
    expect(find.textContaining(exceptionType), findsOneWidget);
    expect(find.textContaining(exceptionMessage), findsOneWidget);
    expect(find.text('Copier'), findsOneWidget);
  }

  void backupWidgetTest(
    String description,
    Future<void> Function(WidgetTester tester) body,
  ) {
    testWidgets(description, (tester) async {
      try {
        await body(tester);
      } finally {
        await tester.pumpWidget(const SizedBox.shrink());
        await tester.pump(const Duration(seconds: 1));
      }
    });
  }

  backupWidgetTest('export warns, sends a dated name and valid JSON', (
    tester,
  ) async {
    await database
        .into(database.works)
        .insert(WorksCompanion.insert(title: 'Livre personnel'));
    await openBackupScreen(tester);

    await tester.tap(find.text(Strings.backupExport));
    await tester.pumpAndSettle();
    expect(find.text(Strings.backupExportWarning), findsOneWidget);
    await tester.tap(find.text(Strings.backupExport).last);
    await tester.pumpAndSettle();

    expect(gateway.savedName, 'bookshelf-sauvegarde-2026-03-04.json');
    final json =
        jsonDecode(utf8.decode(gateway.savedBytes!)) as Map<String, dynamic>;
    expect(json['format'], 'bookshelf-backup');
    expect(json['app_version'], appVersion);
    expect(find.text(Strings.backupExportSuccess(1)), findsOneWidget);
  });

  backupWidgetTest('export filename uses the local date at 23:30', (
    tester,
  ) async {
    fixedNow = DateTime(2026, 12, 6, 23, 30);
    await openBackupScreen(tester);
    await tester.tap(find.text(Strings.backupExport));
    await tester.pumpAndSettle();
    await tester.tap(find.text(Strings.backupExport).last);
    await tester.pumpAndSettle();

    expect(gateway.savedName, 'bookshelf-sauvegarde-2026-12-06.json');
  });

  backupWidgetTest('export filename uses the local date at 00:30', (
    tester,
  ) async {
    fixedNow = DateTime(2026, 12, 7, 0, 30);
    await openBackupScreen(tester);
    await tester.tap(find.text(Strings.backupExport));
    await tester.pumpAndSettle();
    await tester.tap(find.text(Strings.backupExport).last);
    await tester.pumpAndSettle();

    expect(gateway.savedName, 'bookshelf-sauvegarde-2026-12-07.json');
  });

  backupWidgetTest('export cancellation shows no success message', (
    tester,
  ) async {
    gateway.saveResult = BackupFileSaveResult.cancelled;
    await openBackupScreen(tester);

    await tester.tap(find.text(Strings.backupExport));
    await tester.pumpAndSettle();
    await tester.tap(find.text(Strings.backupExport).last);
    await tester.pumpAndSettle();

    expect(gateway.savedName, 'bookshelf-sauvegarde-2026-03-04.json');
    expect(find.text(Strings.backupExportSuccess(0)), findsNothing);
  });

  backupWidgetTest('export errors are reported in French', (tester) async {
    gateway.saveError = StateError('save failed');
    await openBackupScreen(tester);

    await tester.tap(find.text(Strings.backupExport));
    await tester.pumpAndSettle();
    await tester.tap(find.text(Strings.backupExport).last);
    await tester.pumpAndSettle();

    await expectDiagnostic(
      tester,
      message: 'Impossible d’enregistrer le fichier de sauvegarde.',
      exceptionType: 'StateError',
      exceptionMessage: 'save failed',
    );
  });

  backupWidgetTest('export generation errors show technical details', (
    tester,
  ) async {
    backupService.exportError = StateError('encoding failed');
    await openBackupScreen(tester);

    await tester.tap(find.text(Strings.backupExport));
    await tester.pumpAndSettle();
    await tester.tap(find.text(Strings.backupExport).last);
    await tester.pumpAndSettle();

    await expectDiagnostic(
      tester,
      message: 'Impossible de générer le fichier de sauvegarde.',
      exceptionType: 'StateError',
      exceptionMessage: 'encoding failed',
    );
    expect(gateway.savedName, equals(null));
  });

  backupWidgetTest('file reading errors show technical details', (
    tester,
  ) async {
    gateway.pickError = StateError('provider read failed');
    await openBackupScreen(tester);

    await tester.tap(find.text(Strings.backupVerify));
    await tester.pumpAndSettle();

    await expectDiagnostic(
      tester,
      message: 'Impossible de lire le fichier de sauvegarde choisi.',
      exceptionType: 'StateError',
      exceptionMessage: 'provider read failed',
    );
  });

  backupWidgetTest('validation errors show technical details', (tester) async {
    gateway.selectedBytes = Uint8List.fromList(utf8.encode('{'));
    await openBackupScreen(tester);

    await tester.tap(find.text(Strings.backupVerify));
    await tester.pumpAndSettle();

    await expectDiagnostic(
      tester,
      message: 'La validation du fichier de sauvegarde a échoué.',
      exceptionType: 'BackupException',
      exceptionMessage: 'Unexpected end of input',
    );
  });

  backupWidgetTest('file selection cancellation shows no error', (
    tester,
  ) async {
    await openBackupScreen(tester);

    await tester.tap(find.text(Strings.backupVerify));
    await tester.pumpAndSettle();

    expect(find.text('Détails techniques'), findsNothing);
    expect(find.text(Strings.backupInspectFailed), findsNothing);
  });

  backupWidgetTest('verification shows a preview and writes nothing', (
    tester,
  ) async {
    await database
        .into(database.works)
        .insert(WorksCompanion.insert(title: 'Existing'));
    gateway.selectedBytes = Uint8List.fromList(
      utf8.encode(await makeBackup('Incoming')),
    );
    await openBackupScreen(tester);

    await tester.tap(find.text(Strings.backupVerify));
    await tester.pumpAndSettle();

    expect(find.text(Strings.backupPreviewTitle), findsOneWidget);
    expect(find.text('${Strings.backupWorks} : 1'), findsOneWidget);
    expect(await _workTitles(database), ['Existing']);
    expect(safetyStore.savedJson, isEmpty);
  });

  backupWidgetTest('restore creates a safety backup before replacement', (
    tester,
  ) async {
    await database
        .into(database.works)
        .insert(WorksCompanion.insert(title: 'Before'));
    gateway.selectedBytes = Uint8List.fromList(
      utf8.encode(await makeBackup('After')),
    );
    await openBackupScreen(tester);

    await tester.tap(find.text(Strings.backupRestore));
    await tester.pumpAndSettle();
    expect(find.text(Strings.backupPreviewTitle), findsNWidgets(2));
    expect(find.text(Strings.backupConfirmMessage(1, 1)), findsOneWidget);
    expect(safetyStore.savedJson, isEmpty);
    await approveReplacement(tester);

    expect(safetyStore.savedJson, hasLength(1));
    expect(_backupWorkTitles(safetyStore.savedJson.single), ['Before']);
    expect(await _workTitles(database), ['After']);
    expect(find.text('After'), findsOneWidget);
    expect(find.text(Strings.backupRestoreSuccess), findsOneWidget);
  });

  backupWidgetTest('cancelling replacement leaves the database unchanged', (
    tester,
  ) async {
    await database
        .into(database.works)
        .insert(WorksCompanion.insert(title: 'Original'));
    gateway.selectedBytes = Uint8List.fromList(
      utf8.encode(await makeBackup('Incoming')),
    );
    await openBackupScreen(tester);

    await tester.tap(find.text(Strings.backupRestore));
    await tester.pumpAndSettle();
    await tester.tap(find.text(Strings.cancel));
    await tester.pumpAndSettle();

    expect(await _workTitles(database), ['Original']);
    expect(safetyStore.savedJson, isEmpty);
  });

  backupWidgetTest('invalid backup shows validation problems without writes', (
    tester,
  ) async {
    await database
        .into(database.works)
        .insert(WorksCompanion.insert(title: 'Original'));
    final invalid =
        jsonDecode(await makeBackup('Incoming')) as Map<String, dynamic>;
    (invalid['tables'] as List).cast<Map<String, dynamic>>().removeWhere(
      (table) => table['name'] == 'authors',
    );
    gateway.selectedBytes = Uint8List.fromList(
      utf8.encode(jsonEncode(invalid)),
    );
    await openBackupScreen(tester);

    await tester.tap(find.text(Strings.backupRestore));
    await tester.pumpAndSettle();
    await tester.tap(find.text(Strings.backupTechnicalDetails));
    await tester.pumpAndSettle();

    expect(find.textContaining('authors'), findsOneWidget);
    expect(await _workTitles(database), ['Original']);
    expect(safetyStore.savedJson, isEmpty);
  });

  backupWidgetTest('newer backup version has a specific message', (
    tester,
  ) async {
    await database
        .into(database.works)
        .insert(WorksCompanion.insert(title: 'Original'));
    final newer =
        jsonDecode(await makeBackup('Incoming')) as Map<String, dynamic>;
    newer['format_version'] = 3;
    gateway.selectedBytes = Uint8List.fromList(utf8.encode(jsonEncode(newer)));
    await openBackupScreen(tester);

    await tester.tap(find.text(Strings.backupVerify));
    await tester.pumpAndSettle();

    expect(find.text(Strings.backupNewerVersion), findsOneWidget);
    expect(await _workTitles(database), ['Original']);
  });

  backupWidgetTest('safety backup failure abandons the replacement', (
    tester,
  ) async {
    await database
        .into(database.works)
        .insert(WorksCompanion.insert(title: 'Original'));
    gateway.selectedBytes = Uint8List.fromList(
      utf8.encode(await makeBackup('Incoming')),
    );
    safetyStore.saveError = StateError('cannot save');
    await openBackupScreen(tester);

    await tester.tap(find.text(Strings.backupRestore));
    await tester.pumpAndSettle();
    await approveReplacement(tester);

    expect(await _workTitles(database), ['Original']);
    await expectDiagnostic(
      tester,
      message: Strings.backupSafetySaveFailed,
      exceptionType: 'StateError',
      exceptionMessage: 'cannot save',
    );
  });

  backupWidgetTest('replacement errors show technical details', (tester) async {
    await database
        .into(database.works)
        .insert(WorksCompanion.insert(title: 'Original'));
    gateway.selectedBytes = Uint8List.fromList(
      utf8.encode(await makeBackup('Incoming')),
    );
    backupService.restoreError = StateError('database write failed');
    await openBackupScreen(tester);

    await tester.tap(find.text(Strings.backupRestore));
    await tester.pumpAndSettle();
    await approveReplacement(tester);

    expect(await _workTitles(database), ['Original']);
    expect(safetyStore.savedJson, hasLength(1));
    await expectDiagnostic(
      tester,
      message: Strings.backupReplacementFailed,
      exceptionType: 'StateError',
      exceptionMessage: 'database write failed',
    );
  });

  backupWidgetTest('safety backup read errors show technical details', (
    tester,
  ) async {
    safetyStore.backups = [
      SafetyBackupInfo(id: 'safety-1', createdAt: fixedNow, workCount: 1),
    ];
    safetyStore.readError = StateError('backup file disappeared');
    await openBackupScreen(tester);

    await tester.tap(find.text(Strings.backupSafetyRestore));
    await tester.pumpAndSettle();

    await expectDiagnostic(
      tester,
      message: 'Impossible de lire la sauvegarde de sécurité.',
      exceptionType: 'StateError',
      exceptionMessage: 'backup file disappeared',
    );
  });

  backupWidgetTest('safety backup list errors show technical details', (
    tester,
  ) async {
    safetyStore.listError = StateError('backup directory unavailable');
    await openBackupScreen(tester);
    await tester.pumpAndSettle();

    await expectDiagnostic(
      tester,
      message: Strings.backupSafetyListFailed,
      exceptionType: 'StateError',
      exceptionMessage: 'backup directory unavailable',
    );
  });

  backupWidgetTest('security backup can be listed and restored', (
    tester,
  ) async {
    await database
        .into(database.works)
        .insert(WorksCompanion.insert(title: 'Current'));
    final backup = await makeBackup('From safety');
    safetyStore.backups = [
      SafetyBackupInfo(id: 'safety-1', createdAt: fixedNow, workCount: 1),
    ];
    safetyStore.backupsById['safety-1'] = backup;
    await openBackupScreen(tester);

    expect(find.text(Strings.backupSafetyList), findsOneWidget);
    expect(find.text(Strings.libraryBookCount(1)), findsOneWidget);
    await tester.tap(find.text(Strings.backupSafetyRestore));
    await tester.pumpAndSettle();
    await approveReplacement(tester);

    expect(await _workTitles(database), ['From safety']);
    expect(safetyStore.savedJson, hasLength(1));
  });
}

class _FakeGateway implements BackupFileGateway {
  BackupFileSaveResult saveResult = BackupFileSaveResult.saved;
  Object? saveError;
  Object? pickError;
  Uint8List? selectedBytes;
  String? savedName;
  Uint8List? savedBytes;

  @override
  Future<BackupFileSaveResult> saveFile({
    required String suggestedName,
    required Uint8List bytes,
  }) async {
    if (saveError case final error?) throw error;
    savedName = suggestedName;
    savedBytes = bytes;
    return saveResult;
  }

  @override
  Future<Uint8List?> pickBackupFile() async {
    if (pickError case final error?) throw error;
    return selectedBytes;
  }
}

class _FakeSafetyStore implements SafetyBackupStore {
  Object? saveError;
  Object? listError;
  Object? readError;
  final List<String> savedJson = [];
  final Map<String, String> backupsById = {};
  List<SafetyBackupInfo> backups = const [];

  @override
  Future<void> saveBackup(String json) async {
    if (saveError case final error?) throw error;
    savedJson.add(json);
  }

  @override
  Future<List<SafetyBackupInfo>> listBackups() async {
    if (listError case final error?) throw error;
    return backups;
  }

  @override
  Future<String> readBackup(String id) async {
    if (readError case final error?) throw error;
    return backupsById[id]!;
  }
}

class _TestBackupService extends BackupService {
  _TestBackupService(super.database, this.clock) : super(clock: clock);

  final DateTime Function() clock;
  Object? exportError;
  Object? restoreError;

  @override
  Future<String> exportJson({required String appVersion}) async {
    if (exportError case final error?) throw error;
    return super.exportJson(appVersion: appVersion);
  }

  @override
  Future<BackupRestoreResult> restoreReplacingAll(String json) async {
    if (restoreError case final error?) throw error;
    return super.restoreReplacingAll(json);
  }
}

Future<List<String>> _workTitles(AppDatabase database) async =>
    (await database.select(database.works).get())
        .map((work) => work.title)
        .toList();

List<String> _backupWorkTitles(String json) {
  final root = jsonDecode(json) as Map<String, dynamic>;
  final tables = (root['tables'] as List).cast<Map<String, dynamic>>();
  final works = tables.singleWhere((table) => table['name'] == 'works');
  return (works['rows'] as List)
      .cast<Map<String, dynamic>>()
      .map((work) => work['title'] as String)
      .toList();
}
