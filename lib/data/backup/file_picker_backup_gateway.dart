import 'dart:typed_data';

import 'package:file_picker/file_picker.dart';

import '../../domain/backup/backup_file_gateway.dart';

class FilePickerBackupGateway implements BackupFileGateway {
  @override
  Future<BackupFileSaveResult> saveFile({
    required String suggestedName,
    required Uint8List bytes,
  }) async {
    try {
      final result = await FilePicker.saveFile(
        fileName: suggestedName,
        bytes: bytes,
        mimeType: 'application/json',
        dialogTitle: 'Enregistrer la sauvegarde',
      );
      return result == null
          ? BackupFileSaveResult.cancelled
          : BackupFileSaveResult.saved;
    } catch (error, stackTrace) {
      throw BackupFileGatewayException(
        operation: BackupFileOperation.save,
        cause: error,
        stackTrace: stackTrace,
      );
    }
  }

  @override
  Future<Uint8List?> pickBackupFile() async {
    try {
      final file = await FilePicker.pickFile(
        type: FileType.custom,
        allowedExtensions: const ['json'],
        dialogTitle: 'Choisir une sauvegarde',
      );
      return await file?.readAsBytes();
    } catch (error, stackTrace) {
      throw BackupFileGatewayException(
        operation: BackupFileOperation.read,
        cause: error,
        stackTrace: stackTrace,
      );
    }
  }
}
