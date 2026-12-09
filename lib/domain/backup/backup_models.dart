enum BackupErrorKind {
  invalidJson,
  unknownFormat,
  newerFormatVersion,
  tooLarge,
  validation,
  restoreFailed,
}

class BackupProblem {
  const BackupProblem({this.table, this.rowId, required this.reason});

  final String? table;
  final String? rowId;
  final String reason;

  @override
  String toString() {
    final location = [
      if (table != null) table,
      if (rowId != null) 'ligne $rowId',
    ].join(', ');
    return location.isEmpty ? reason : '$location : $reason';
  }
}

class BackupException implements Exception {
  const BackupException(
    this.kind,
    this.message, {
    this.problems = const [],
    this.cause,
    this.stackTrace,
  });

  final BackupErrorKind kind;
  final String message;
  final List<BackupProblem> problems;
  final Object? cause;
  final StackTrace? stackTrace;

  @override
  String toString() => message;
}

class BackupPreview {
  const BackupPreview({
    required this.formatVersion,
    required this.exportedAt,
    required this.appVersion,
    required this.rowCounts,
    required this.warnings,
  });

  final int formatVersion;
  final DateTime exportedAt;
  final String appVersion;
  final Map<String, int> rowCounts;
  final List<String> warnings;
}

class BackupRestoreResult {
  const BackupRestoreResult(this.rowCounts, {this.networkWasEnabled = false});

  final Map<String, int> rowCounts;
  final bool networkWasEnabled;
}
