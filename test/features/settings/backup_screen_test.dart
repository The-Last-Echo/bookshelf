import 'dart:convert';
import 'dart:typed_data';

import 'package:bookshelf/core/app_info.dart';
import 'package:bookshelf/core/providers.dart';
import 'package:bookshelf/core/strings.dart';
import 'package:bookshelf/data/backup/backup_service.dart';
import 'package:bookshelf/data/database/app_database.dart';
import 'package:bookshelf/domain/backup/backup_file_gateway.dart';
import 'package:bookshelf/domain/backup/safety_backup_store.dart';
import 'package:bookshelf/main.dart';
import 'package:drift/drift.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  final fixedNow = DateTime.utc(2026, 3, 4, 12);
  late AppDatabase database;
  late _FakeGateway gateway;
  late _FakeSafetyStore safetyStore;

  setUp(() {
    database = AppDatabase.forTesting();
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
    final source = AppDatabase.forTesting();
    try {
      await source
          .into(source.works)
          .insert(WorksCompanion.insert(title: title));
      return await BackupService(
        source,
        clock: () => fixedNow,
      ).exportJson(appVersion: appVersion);
    } finally {
      await source.close();
    }
  }

  Future<void> approveReplacement(WidgetTester tester) async {
    await tester.tap(find.text(Strings.backupReplace));
    await tester.pumpAndSettle();
  }

  testWidgets('export warns, sends a dated name and valid JSON', (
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

  testWidgets('export cancellation shows no success message', (tester) async {
    gateway.saveResult = BackupFileSaveResult.cancelled;
    await openBackupScreen(tester);

    await tester.tap(find.text(Strings.backupExport));
    await tester.pumpAndSettle();
    await tester.tap(find.text(Strings.backupExport).last);
    await tester.pumpAndSettle();

    expect(gateway.savedName, 'bookshelf-sauvegarde-2026-03-04.json');
    expect(find.text(Strings.backupExportSuccess(0)), findsNothing);
  });

  testWidgets('export errors are reported in French', (tester) async {
    gateway.saveError = StateError('save failed');
    await openBackupScreen(tester);

    await tester.tap(find.text(Strings.backupExport));
    await tester.pumpAndSettle();
    await tester.tap(find.text(Strings.backupExport).last);
    await tester.pumpAndSettle();

    expect(find.text(Strings.backupExportFailed), findsOneWidget);
  });

  testWidgets('verification shows a preview and writes nothing', (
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

  testWidgets('restore creates a safety backup before replacement', (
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
    expect(find.text(Strings.backupPreviewTitle), findsOneWidget);
    expect(find.text(Strings.backupConfirmMessage(1, 1)), findsOneWidget);
    expect(safetyStore.savedJson, isEmpty);
    await approveReplacement(tester);

    expect(safetyStore.savedJson, hasLength(1));
    expect(_backupWorkTitles(safetyStore.savedJson.single), ['Before']);
    expect(await _workTitles(database), ['After']);
    expect(find.text('After'), findsOneWidget);
    expect(find.text(Strings.backupRestoreSuccess), findsOneWidget);
  });

  testWidgets('cancelling replacement leaves the database unchanged', (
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

  testWidgets('invalid backup shows validation problems without writes', (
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

    expect(find.textContaining('authors'), findsOneWidget);
    expect(await _workTitles(database), ['Original']);
    expect(safetyStore.savedJson, isEmpty);
  });

  testWidgets('newer backup version has a specific message', (tester) async {
    await database
        .into(database.works)
        .insert(WorksCompanion.insert(title: 'Original'));
    final newer =
        jsonDecode(await makeBackup('Incoming')) as Map<String, dynamic>;
    newer['format_version'] = 2;
    gateway.selectedBytes = Uint8List.fromList(utf8.encode(jsonEncode(newer)));
    await openBackupScreen(tester);

    await tester.tap(find.text(Strings.backupVerify));
    await tester.pumpAndSettle();

    expect(find.text(Strings.backupNewerVersion), findsOneWidget);
    expect(await _workTitles(database), ['Original']);
  });

  testWidgets('safety backup failure abandons the replacement', (tester) async {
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
    expect(find.text(Strings.backupSafetySaveFailed), findsOneWidget);
  });

  testWidgets('security backup can be listed and restored', (tester) async {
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
  final List<String> savedJson = [];
  final Map<String, String> backupsById = {};
  List<SafetyBackupInfo> backups = const [];

  @override
  Future<void> saveBackup(String json) async {
    if (saveError case final error?) throw error;
    savedJson.add(json);
  }

  @override
  Future<List<SafetyBackupInfo>> listBackups() async => backups;

  @override
  Future<String> readBackup(String id) async => backupsById[id]!;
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
