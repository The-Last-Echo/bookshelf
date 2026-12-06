import 'dart:typed_data';

enum BackupFileSaveResult { saved, cancelled }

abstract interface class BackupFileGateway {
  Future<BackupFileSaveResult> saveFile({
    required String suggestedName,
    required Uint8List bytes,
  });

  Future<Uint8List?> pickBackupFile();
}
