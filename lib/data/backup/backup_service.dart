import 'dart:convert';

import 'package:drift/drift.dart';

import '../../domain/backup/backup_models.dart';
import '../database/app_database.dart';

const _formatName = 'bookshelf-backup';
const _formatVersion = 2;
const _maximumBytes = 50 * 1024 * 1024;
const _maximumProblems = 20;

const _calendarDateColumns = {
  'copies.purchase_date',
  'readings.started_at',
  'readings.finished_at',
  'loans.start_date',
  'loans.due_date',
  'loans.returned_date',
};

class _ColumnSpec {
  const _ColumnSpec(this.name, this.type, {this.nullable = false});

  final String name;
  final String type;
  final bool nullable;
}

class _TableSpec {
  const _TableSpec(this.name, this.columns, {this.foreignKeys = const {}});

  final String name;
  final List<_ColumnSpec> columns;
  final Map<String, String> foreignKeys;
}

const _common = [
  _ColumnSpec('id', 'text'),
  _ColumnSpec('created_at', 'instant'),
  _ColumnSpec('updated_at', 'instant'),
  _ColumnSpec('deleted_at', 'instant', nullable: true),
];

_ColumnSpec _field(String name, String type, {bool nullable = false}) =>
    _ColumnSpec(name, type, nullable: nullable);

final _tables = [
  _TableSpec('authors', [..._common, _field('name', 'text')]),
  _TableSpec('genres', [..._common, _field('name', 'text')]),
  _TableSpec('works', [
    ..._common,
    _field('title', 'text'),
    _field('summary', 'text', nullable: true),
    _field('is_favorite', 'bool'),
  ]),
  _TableSpec('collections', [..._common, _field('name', 'text')]),
  _TableSpec('app_settings', [
    ..._common,
    _field('key', 'text'),
    _field('value', 'text'),
  ]),
  _TableSpec(
    'editions',
    [
      ..._common,
      _field('work_id', 'text'),
      _field('isbn', 'text', nullable: true),
      _field('publisher', 'text', nullable: true),
      _field('page_count', 'int', nullable: true),
      _field('language', 'text', nullable: true),
      _field('cover_path', 'text', nullable: true),
      _field('format', 'text'),
    ],
    foreignKeys: {'work_id': 'works'},
  ),
  _TableSpec(
    'copies',
    [
      ..._common,
      _field('edition_id', 'text'),
      _field('ownership', 'text'),
      _field('purchase_date', 'date', nullable: true),
      _field('purchase_price_cents', 'int', nullable: true),
      _field('currency', 'text'),
      _field('purchase_place', 'text', nullable: true),
      _field('condition', 'text', nullable: true),
    ],
    foreignKeys: {'edition_id': 'editions'},
  ),
  _TableSpec(
    'readings',
    [
      ..._common,
      _field('work_id', 'text'),
      _field('copy_id', 'text', nullable: true),
      _field('started_at', 'date', nullable: true),
      _field('finished_at', 'date', nullable: true),
      _field('finished_precision', 'text', nullable: true),
      _field('status', 'text'),
      _field('rating_half_stars', 'int', nullable: true),
    ],
    foreignKeys: {'work_id': 'works', 'copy_id': 'copies'},
  ),
  _TableSpec(
    'reading_progress',
    [
      ..._common,
      _field('reading_id', 'text'),
      _field('recorded_at', 'instant'),
      _field('current_page', 'int'),
    ],
    foreignKeys: {'reading_id': 'readings'},
  ),
  _TableSpec(
    'loans',
    [
      ..._common,
      _field('copy_id', 'text'),
      _field('direction', 'text'),
      _field('person_name', 'text'),
      _field('start_date', 'date'),
      _field('due_date', 'date', nullable: true),
      _field('returned_date', 'date', nullable: true),
    ],
    foreignKeys: {'copy_id': 'copies'},
  ),
  _TableSpec(
    'quotes',
    [
      ..._common,
      _field('work_id', 'text'),
      _field('text', 'text'),
      _field('page', 'int', nullable: true),
    ],
    foreignKeys: {'work_id': 'works'},
  ),
  _TableSpec(
    'notes',
    [..._common, _field('work_id', 'text'), _field('text', 'text')],
    foreignKeys: {'work_id': 'works'},
  ),
  _TableSpec(
    'work_authors',
    [..._common, _field('work_id', 'text'), _field('author_id', 'text')],
    foreignKeys: {'work_id': 'works', 'author_id': 'authors'},
  ),
  _TableSpec(
    'work_genres',
    [..._common, _field('work_id', 'text'), _field('genre_id', 'text')],
    foreignKeys: {'work_id': 'works', 'genre_id': 'genres'},
  ),
  _TableSpec(
    'collection_works',
    [..._common, _field('collection_id', 'text'), _field('work_id', 'text')],
    foreignKeys: {'collection_id': 'collections', 'work_id': 'works'},
  ),
];

final _tablesByName = {for (final table in _tables) table.name: table};
final _exportTables = _tables.map((table) => table.name).toList();

class BackupService {
  BackupService(this._database, {DateTime Function()? clock})
    : _clock = clock ?? DateTime.now;

  final AppDatabase _database;
  final DateTime Function() _clock;
  late final _columnTypes = {
    for (final spec in _tables)
      spec.name: {
        for (final column in spec.columns)
          column.name: _resolveDriftType(spec, column),
      },
  };

  Future<String> exportJson({required String appVersion}) async {
    final tables = <Map<String, Object?>>[];
    for (final name in _exportTables) {
      final spec = _tablesByName[name]!;
      final types = {
        for (final column in spec.columns)
          column.name: _typeFromDrift(spec, column),
      };
      final columns = spec.columns.map((column) => column.name).join(', ');
      final rows = await _database
          .customSelect(
            'SELECT $columns FROM ${_quoteIdentifier(name)} '
            'ORDER BY created_at, id',
          )
          .get();
      tables.add({
        'name': name,
        'rows': [
          for (final row in rows)
            {
              for (final column in spec.columns)
                column.name: _encodeValue(
                  row.data[column.name],
                  types[column.name]!,
                ),
            },
        ],
      });
    }

    final exportedAt = _clock().toUtc();
    return const JsonEncoder.withIndent('  ').convert({
      'format': _formatName,
      'format_version': _formatVersion,
      'app_version': appVersion,
      'database_schema_version': _database.schemaVersion,
      'exported_at': exportedAt.toIso8601String(),
      'tables': tables,
    });
  }

  BackupPreview inspect(String json) {
    if (utf8.encode(json).length > _maximumBytes) {
      throw const BackupException(
        BackupErrorKind.tooLarge,
        'Le fichier de sauvegarde dépasse 50 Mo.',
      );
    }

    Object? decoded;
    try {
      decoded = jsonDecode(json);
    } on FormatException catch (error, stackTrace) {
      throw BackupException(
        BackupErrorKind.invalidJson,
        'Le fichier JSON est invalide.',
        cause: error,
        stackTrace: stackTrace,
      );
    }
    if (decoded is! Map<String, dynamic>) {
      throw const BackupException(
        BackupErrorKind.validation,
        'La racine du fichier doit être un objet JSON.',
        problems: [BackupProblem(reason: 'objet racine attendu')],
      );
    }
    if (decoded['format'] != _formatName) {
      throw const BackupException(
        BackupErrorKind.unknownFormat,
        'Format de sauvegarde inconnu.',
      );
    }
    final version = decoded['format_version'];
    if (version is int && version > _formatVersion) {
      throw const BackupException(
        BackupErrorKind.newerFormatVersion,
        'Ce fichier a été créé par une version plus récente de l’application.',
      );
    }

    final problems = <BackupProblem>[];
    final warnings = <String>[];
    const rootFields = {
      'format',
      'format_version',
      'app_version',
      'database_schema_version',
      'exported_at',
      'tables',
    };
    for (final field in decoded.keys) {
      if (!rootFields.contains(field)) {
        warnings.add('Champ inconnu ignoré : $field');
      }
    }

    void problem(String? table, String? id, String reason) {
      if (problems.length < _maximumProblems) {
        problems.add(BackupProblem(table: table, rowId: id, reason: reason));
      }
    }

    if (version is! int) {
      problem(null, null, 'format_version doit être un entier');
    }
    if (version is int && version < 1) {
      problem(null, null, 'format_version doit être positif');
    }
    final appVersion = decoded['app_version'];
    if (appVersion is! String) {
      problem(null, null, 'app_version doit être un texte');
    }
    final schemaVersion = decoded['database_schema_version'];
    if (schemaVersion is! int) {
      problem(null, null, 'database_schema_version doit être un entier');
    }
    final exportedAt = _parseUtcInstant(decoded['exported_at']);
    if (exportedAt == null) {
      problem(null, null, 'exported_at doit être une date UTC ISO-8601');
    }
    final rawTables = decoded['tables'];
    if (rawTables is! List) {
      problem(null, null, 'tables doit être un tableau');
    }

    final incoming = <String, List<dynamic>>{};
    if (rawTables is List) {
      for (final rawTable in rawTables) {
        if (rawTable is! Map<String, dynamic> ||
            rawTable['name'] is! String ||
            rawTable['rows'] is! List) {
          problem(null, null, 'entrée de table invalide');
          continue;
        }
        final name = rawTable['name'] as String;
        if (!_tablesByName.containsKey(name)) {
          warnings.add('Table inconnue ignorée : $name');
          continue;
        }
        if (incoming.containsKey(name)) {
          problem(name, null, 'table présente plusieurs fois');
          continue;
        }
        incoming[name] = rawTable['rows'] as List<dynamic>;
      }
    }

    for (final spec in _tables) {
      if (!incoming.containsKey(spec.name)) {
        if (!(version == 1 && spec.name == 'app_settings')) {
          problem(spec.name, null, 'table obligatoire absente');
        } else {
          incoming[spec.name] = [];
        }
      }
    }

    final rowsByTable = <String, List<Map<String, Object?>>>{};
    final idsByTable = <String, Set<String>>{};
    for (final spec in _tables) {
      final rawRows = incoming[spec.name];
      if (rawRows == null) continue;
      final tableRows = <Map<String, Object?>>[];
      final ids = <String>{};
      for (var index = 0; index < rawRows.length; index++) {
        final rawRow = rawRows[index];
        if (rawRow is! Map<String, dynamic>) {
          problem(spec.name, '$index', 'la ligne doit être un objet');
          continue;
        }
        final rowId = rawRow['id'] is String
            ? rawRow['id'] as String
            : '$index';
        final row = <String, Object?>{};
        for (final key in rawRow.keys) {
          if (!spec.columns.any((column) => column.name == key)) {
            warnings.add('Champ inconnu ignoré : ${spec.name}.$key');
          }
        }
        for (final column in spec.columns) {
          if (!rawRow.containsKey(column.name)) {
            if (!column.nullable) {
              problem(
                spec.name,
                rowId,
                'champ obligatoire absent : ${column.name}',
              );
              continue;
            }
            row[column.name] = null;
            continue;
          }
          final value = rawRow[column.name];
          if (value == null) {
            if (!column.nullable) {
              problem(spec.name, rowId, '${column.name} ne peut pas être null');
            }
            row[column.name] = null;
            continue;
          }
          final type = _typeFromDrift(spec, column);
          final normalized = _validateValue(value, type);
          if (normalized == _invalid) {
            problem(
              spec.name,
              rowId,
              'type ou valeur invalide pour ${column.name}',
            );
          } else {
            row[column.name] = normalized;
          }
        }
        final id = row['id'];
        if (id is String && !ids.add(id)) {
          problem(spec.name, id, 'identifiant dupliqué dans la table');
        }
        _validateDomainValues(spec.name, row, rowId, problem);
        tableRows.add(row);
      }
      rowsByTable[spec.name] = tableRows;
      idsByTable[spec.name] = ids;
    }

    for (final spec in _tables) {
      for (final row
          in rowsByTable[spec.name] ?? const <Map<String, Object?>>[]) {
        final id = row['id'] as String?;
        for (final entry in spec.foreignKeys.entries) {
          final foreignId = row[entry.key];
          if (foreignId == null) continue;
          final referencedIds = idsByTable[entry.value];
          if (foreignId is! String ||
              referencedIds == null ||
              !referencedIds.contains(foreignId)) {
            problem(
              spec.name,
              id,
              'clé étrangère ${entry.key} absente de ${entry.value}',
            );
          }
        }
      }
    }

    final readings = rowsByTable['readings'] ?? const <Map<String, Object?>>[];
    for (final row in readings) {
      final id = row['id'] as String?;
      final finishedAt = row['finished_at'];
      final precision = row['finished_precision'];
      if ((finishedAt == null) != (precision == null)) {
        problem(
          'readings',
          id,
          'finished_at et finished_precision doivent être renseignés ensemble',
        );
      }
      if (row['status'] == 'in_progress' && row['started_at'] == null) {
        problem('readings', id, 'une lecture en cours exige started_at');
      }
      final startedAt = row['started_at'];
      if (startedAt is DateTime &&
          finishedAt is DateTime &&
          precision is String) {
        final endOfPeriod = switch (precision) {
          'day' => finishedAt,
          'month' => DateTime.utc(finishedAt.year, finishedAt.month + 1, 0),
          'year' => DateTime.utc(finishedAt.year, 12, 31),
          _ => null,
        };
        if (endOfPeriod != null && startedAt.isAfter(endOfPeriod)) {
          problem(
            'readings',
            id,
            'started_at est postérieur à la période de finished_at',
          );
        }
      }
    }

    if (problems.isNotEmpty) {
      throw BackupException(
        BackupErrorKind.validation,
        'La sauvegarde contient ${problems.length} problème(s) : '
        '${problems.join('; ')}',
        problems: List.unmodifiable(problems),
      );
    }

    return BackupPreview(
      formatVersion: version as int,
      exportedAt: exportedAt!,
      appVersion: appVersion as String,
      rowCounts: {
        for (final spec in _tables) spec.name: rowsByTable[spec.name]!.length,
      },
      warnings: List.unmodifiable(warnings),
    );
  }

  Future<BackupRestoreResult> restoreReplacingAll(String json) async {
    inspect(json);
    final parsed = jsonDecode(json) as Map<String, dynamic>;
    final tables = (parsed['tables'] as List).cast<Map<String, dynamic>>();
    final rowsByTable = {
      for (final table in tables)
        if (_tablesByName.containsKey(table['name']))
          table['name'] as String: (table['rows'] as List)
              .cast<Map<String, dynamic>>(),
    };
    rowsByTable.putIfAbsent('app_settings', () => <Map<String, dynamic>>[]);
    final rowCounts = {
      for (final spec in _tables)
        spec.name:
            (rowsByTable[spec.name] ?? const <Map<String, dynamic>>[]).length,
    };
    final networkWasEnabled = rowsByTable['app_settings']!.any(
      (row) => row['key'] == 'online_lookup_enabled' && row['value'] == 'true',
    );
    try {
      await _database.transaction(() async {
        for (final name in _exportTables.reversed) {
          await _database.customStatement(
            'DELETE FROM ${_quoteIdentifier(name)}',
          );
        }
        for (final name in _exportTables) {
          final spec = _tablesByName[name]!;
          final columns = spec.columns.map((column) => column.name).toList();
          final placeholders = List.filled(columns.length, '?').join(', ');
          final statement =
              'INSERT INTO ${_quoteIdentifier(name)} '
              '(${columns.join(', ')}) VALUES ($placeholders)';
          final batch = <Map<String, dynamic>>[];
          for (final row in rowsByTable[name]!) {
            batch.add(row);
            if (batch.length == 200) {
              await _insertRows(spec, statement, batch);
              batch.clear();
            }
          }
          if (batch.isNotEmpty) await _insertRows(spec, statement, batch);
        }
        await _database.customStatement(
          "UPDATE app_settings SET value = 'false' "
          "WHERE key = 'online_lookup_enabled'",
        );
      });
      _database.markTablesUpdated(_database.allTables);
    } catch (error, stackTrace) {
      throw BackupException(
        BackupErrorKind.restoreFailed,
        'La restauration a échoué ; la base de données a été conservée.',
        cause: error,
        stackTrace: stackTrace,
      );
    }
    return BackupRestoreResult(rowCounts, networkWasEnabled: networkWasEnabled);
  }

  Future<void> _insertRows(
    _TableSpec spec,
    String statement,
    List<Map<String, dynamic>> rows,
  ) async {
    await _database.batch((batch) {
      for (final row in rows) {
        batch.customStatement(statement, [
          for (final column in spec.columns)
            _sqlValue(row[column.name], _typeFromDrift(spec, column)),
        ]);
      }
    });
  }

  String _typeFromDrift(_TableSpec spec, _ColumnSpec column) {
    return _columnTypes[spec.name]![column.name]!;
  }

  String _resolveDriftType(_TableSpec spec, _ColumnSpec column) {
    final table = _database.allTables.singleWhere(
      (candidate) => candidate.actualTableName == spec.name,
    );
    final driftColumn = table.$columns.singleWhere(
      (candidate) => candidate.name == column.name,
    );
    if (driftColumn.type == DriftSqlType.dateTime) {
      return _calendarDateColumns.contains('${spec.name}.${column.name}')
          ? 'date'
          : 'instant';
    }
    final driftType = switch (driftColumn.type) {
      DriftSqlType.string => 'text',
      DriftSqlType.int => 'int',
      DriftSqlType.bool => 'bool',
      _ => throw StateError(
        'Type Drift non pris en charge pour ${spec.name}.${column.name}: '
        '${driftColumn.type}',
      ),
    };
    if (driftType != column.type) {
      throw StateError(
        'Type de sauvegarde incohérent pour ${spec.name}.${column.name}: '
        '$driftType / ${column.type}',
      );
    }
    return driftType;
  }
}

const _invalid = Object();

Object? _validateValue(Object? value, String type) {
  switch (type) {
    case 'text':
      return value is String ? value : _invalid;
    case 'int':
      return value is int ? value : _invalid;
    case 'bool':
      return value is bool ? value : _invalid;
    case 'instant':
    case 'date':
      final date = _parseUtcInstant(value);
      if (date == null) return _invalid;
      if (type == 'date' &&
          (date.hour != 0 ||
              date.minute != 0 ||
              date.second != 0 ||
              date.millisecond != 0 ||
              date.microsecond != 0)) {
        return _invalid;
      }
      return date;
    default:
      return _invalid;
  }
}

DateTime? _parseUtcInstant(Object? value) {
  if (value is! String || !value.endsWith('Z')) return null;
  final match = RegExp(
    r'^(\d{4})-(\d{2})-(\d{2})T(\d{2}):(\d{2}):(\d{2})(?:\.(\d{1,6}))?Z$',
  ).firstMatch(value);
  if (match == null) return null;
  try {
    final parsed = DateTime.parse(value);
    if (!parsed.isUtc ||
        parsed.year != int.parse(match[1]!) ||
        parsed.month != int.parse(match[2]!) ||
        parsed.day != int.parse(match[3]!) ||
        parsed.hour != int.parse(match[4]!) ||
        parsed.minute != int.parse(match[5]!) ||
        parsed.second != int.parse(match[6]!)) {
      return null;
    }
    return parsed;
  } on FormatException {
    return null;
  }
}

void _validateDomainValues(
  String table,
  Map<String, Object?> row,
  String rowId,
  void Function(String?, String?, String) problem,
) {
  final checks = <String, Set<String>>{
    'copies.ownership': {'owned', 'borrowed'},
    'loans.direction': {'lent', 'borrowed'},
    'readings.status': {'in_progress', 'finished', 'abandoned'},
    'readings.finished_precision': {'day', 'month', 'year'},
  };
  for (final entry in checks.entries) {
    final parts = entry.key.split('.');
    if (parts.first == table &&
        row[parts.last] != null &&
        !entry.value.contains(row[parts.last])) {
      problem(table, rowId, 'valeur d’énumération invalide pour ${parts.last}');
    }
  }
  final rating = row['rating_half_stars'];
  if (table == 'readings' &&
      rating != null &&
      (rating is! int || rating < 1 || rating > 10)) {
    problem(table, rowId, 'la note doit être comprise entre 1 et 10');
  }
}

Object? _encodeValue(Object? value, String type) {
  if (value == null) return null;
  if (type == 'instant' || type == 'date') {
    if (value is DateTime) return value.toUtc().toIso8601String();
    if (value is int) {
      return DateTime.fromMillisecondsSinceEpoch(
        value * 1000,
        isUtc: true,
      ).toIso8601String();
    }
  }
  if (type == 'bool' && value is int) return value != 0;
  return value;
}

Object? _sqlValue(Object? value, String type) {
  if ((type == 'date' || type == 'instant') && value is String) {
    return DateTime.parse(value).toUtc().millisecondsSinceEpoch ~/ 1000;
  }
  if (value is DateTime) {
    return value.toUtc().millisecondsSinceEpoch ~/ 1000;
  }
  if (value is bool) return value ? 1 : 0;
  return value;
}

String _quoteIdentifier(String value) => '"$value"';
