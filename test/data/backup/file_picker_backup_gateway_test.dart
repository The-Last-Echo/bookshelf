import 'package:bookshelf/data/backup/file_picker_backup_gateway.dart';
import 'package:bookshelf/domain/backup/backup_file_gateway.dart';
import 'package:file_picker/file_picker.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  late FilePickerPlatform originalPlatform;
  late _FakeFilePickerPlatform platform;
  late FilePickerBackupGateway gateway;

  setUp(() {
    originalPlatform = FilePickerPlatform.instance;
    platform = _FakeFilePickerPlatform();
    FilePickerPlatform.instance = platform;
    gateway = FilePickerBackupGateway();
  });

  tearDown(() {
    FilePickerPlatform.instance = originalPlatform;
  });

  test('save exceptions keep the plugin error and stack trace', () async {
    final pluginError = PlatformException(
      code: 'write_failed',
      message: 'Document provider refused the write',
    );
    platform.saveError = pluginError;

    await expectLater(
      gateway.saveFile(suggestedName: 'bookshelf.json', bytes: Uint8List(0)),
      throwsA(
        isA<BackupFileGatewayException>()
            .having(
              (error) => error.operation,
              'operation',
              BackupFileOperation.save,
            )
            .having((error) => error.cause, 'cause', same(pluginError))
            .having(
              (error) => error.stackTrace.toString(),
              'stackTrace',
              isNotEmpty,
            ),
      ),
    );
  });

  test('file read exceptions keep the original cause', () async {
    final readError = StateError('content provider read failed');
    platform.pickedFile = _FailingReadFile(readError);

    await expectLater(
      gateway.pickBackupFile(),
      throwsA(
        isA<BackupFileGatewayException>()
            .having(
              (error) => error.operation,
              'operation',
              BackupFileOperation.read,
            )
            .having((error) => error.cause, 'cause', same(readError)),
      ),
    );
  });

  test('pick exceptions keep the plugin error and stack trace', () async {
    final pluginError = PlatformException(
      code: 'read_failed',
      message: 'Document provider refused the read',
    );
    platform.pickError = pluginError;

    await expectLater(
      gateway.pickBackupFile(),
      throwsA(
        isA<BackupFileGatewayException>()
            .having(
              (error) => error.operation,
              'operation',
              BackupFileOperation.read,
            )
            .having((error) => error.cause, 'cause', same(pluginError))
            .having(
              (error) => error.stackTrace.toString(),
              'stackTrace',
              isNotEmpty,
            ),
      ),
    );
  });

  test('null plugin results remain cancellations', () async {
    expect(
      await gateway.saveFile(
        suggestedName: 'bookshelf.json',
        bytes: Uint8List(0),
      ),
      BackupFileSaveResult.cancelled,
    );
    expect(await gateway.pickBackupFile(), isNull);
  });
}

class _FakeFilePickerPlatform extends FilePickerPlatform {
  Object? saveError;
  Object? pickError;
  PlatformFile? pickedFile;

  @override
  Future<Uri?> saveFile({
    required String fileName,
    required Uint8List bytes,
    required String mimeType,
    String? dialogTitle,
    String? initialDirectory,
    List<String>? allowedExtensions,
    dynamic Function(FilePickerStatus)? onFileSaving,
    DarwinOptions darwinOptions = const DarwinOptions(),
    WindowsOptions windowsOptions = const WindowsOptions(),
    LinuxOptions linuxOptions = const LinuxOptions(),
    WebOptions webOptions = const WebOptions(),
  }) async {
    if (saveError case final error?) throw error;
    return null;
  }

  @override
  Future<PlatformFile?> pickFile({
    String? dialogTitle,
    String? initialDirectory,
    FileType type = FileType.any,
    List<String>? allowedExtensions,
    void Function(FilePickerStatus)? onFileLoading,
    int compressionQuality = 0,
    AndroidOptions androidOptions = const AndroidOptions(),
    DarwinOptions darwinOptions = const DarwinOptions(),
    WindowsOptions windowsOptions = const WindowsOptions(),
    LinuxOptions linuxOptions = const LinuxOptions(),
    WebOptions webOptions = const WebOptions(),
  }) async {
    if (pickError case final error?) throw error;
    return pickedFile;
  }
}

base class _FailingReadFile extends PlatformFile {
  _FailingReadFile(this.error);

  final Object error;

  @override
  dynamic noSuchMethod(Invocation invocation) {
    if (invocation.memberName == #readAsBytes) throw error;
    return super.noSuchMethod(invocation);
  }
}
