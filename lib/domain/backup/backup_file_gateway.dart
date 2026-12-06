import 'dart:typed_data';

enum BackupFileSaveResult { saved, cancelled }

enum BackupFileOperation { save, read }

class BackupFileGatewayException implements Exception {
  const BackupFileGatewayException({
    required this.operation,
    required this.cause,
    required this.stackTrace,
  });

  final BackupFileOperation operation;
  final Object cause;
  final StackTrace stackTrace;

  @override
  String toString() =>
      'Backup file ${operation.name} failed: ${cause.runtimeType}: $cause';
}

abstract interface class BackupFileGateway {
  Future<BackupFileSaveResult> saveFile({
    required String suggestedName,
    required Uint8List bytes,
  });

  Future<Uint8List?> pickBackupFile();
}
