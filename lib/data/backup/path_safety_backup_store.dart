import 'dart:convert';
import 'dart:io';

import 'package:path_provider/path_provider.dart';

import '../../domain/backup/safety_backup_store.dart';

class PathSafetyBackupStore implements SafetyBackupStore {
  PathSafetyBackupStore({this.directory, DateTime Function()? clock})
    : _clock = clock ?? DateTime.now;

  final Directory? directory;
  final DateTime Function() _clock;

  Future<Directory> _resolveDirectory() async {
    final base = directory ?? await getApplicationSupportDirectory();
    return Directory('${base.path}${Platform.pathSeparator}safety_backups');
  }

  @override
  Future<void> saveBackup(String json) async {
    final directory = await _resolveDirectory();
    await directory.create(recursive: true);
    final id = _clock().toUtc().microsecondsSinceEpoch.toString();
    await File('${directory.path}${Platform.pathSeparator}$id.json')
        .writeAsString(json, encoding: utf8, flush: true);
    await _rotate(directory);
  }

  @override
  Future<List<SafetyBackupInfo>> listBackups() async {
    final directory = await _resolveDirectory();
    if (!await directory.exists()) return const [];
    final backups = <SafetyBackupInfo>[];
    await for (final entity in directory.list(followLinks: false)) {
      if (entity is! File) continue;
      final name = entity.uri.pathSegments.last;
      if (!name.endsWith('.json')) continue;
      final id = name.substring(0, name.length - 5);
      final timestamp = int.tryParse(id);
      if (timestamp == null) continue;
      final decoded = jsonDecode(await entity.readAsString());
      if (decoded is! Map<String, dynamic>) {
        throw const FormatException('Sauvegarde de sécurité invalide.');
      }
      final tables = decoded['tables'];
      if (tables is! List) {
        throw const FormatException('Sauvegarde de sécurité invalide.');
      }
      final works = tables.whereType<Map<String, dynamic>>().where(
        (table) => table['name'] == 'works',
      );
      final workTable = works.firstOrNull;
      final rows = workTable?['rows'];
      if (rows is! List) {
        throw const FormatException('Sauvegarde de sécurité invalide.');
      }
      backups.add(
        SafetyBackupInfo(
          id: id,
          createdAt: DateTime.fromMicrosecondsSinceEpoch(
            timestamp,
            isUtc: true,
          ),
          workCount: rows.length,
        ),
      );
    }
    backups.sort((left, right) => right.createdAt.compareTo(left.createdAt));
    return List.unmodifiable(backups);
  }

  @override
  Future<String> readBackup(String id) async {
    if (!RegExp(r'^\d+$').hasMatch(id)) {
      throw ArgumentError.value(
        id,
        'id',
        'Identifiant de sauvegarde invalide.',
      );
    }
    final directory = await _resolveDirectory();
    return File('${directory.path}${Platform.pathSeparator}$id.json')
        .readAsString();
  }

  Future<void> _rotate(Directory directory) async {
    final backups = await listBackups();
    for (final backup in backups.skip(3)) {
      await File('${directory.path}${Platform.pathSeparator}${backup.id}.json')
          .delete();
    }
  }
}
