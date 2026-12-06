import 'dart:typed_data';

import 'package:file_picker/file_picker.dart';

import '../../domain/backup/backup_file_gateway.dart';

class FilePickerBackupGateway implements BackupFileGateway {
  @override
  Future<BackupFileSaveResult> saveFile({
    required String suggestedName,
    required Uint8List bytes,
  }) async {
    final result = await FilePicker.saveFile(
      fileName: suggestedName,
      bytes: bytes,
      mimeType: 'application/json',
      dialogTitle: 'Enregistrer la sauvegarde',
    );
    return result == null
        ? BackupFileSaveResult.cancelled
        : BackupFileSaveResult.saved;
  }

  @override
  Future<Uint8List?> pickBackupFile() async {
    final file = await FilePicker.pickFile(
      type: FileType.custom,
      allowedExtensions: const ['json'],
      dialogTitle: 'Choisir une sauvegarde',
    );
    return file?.readAsBytes();
  }
}
