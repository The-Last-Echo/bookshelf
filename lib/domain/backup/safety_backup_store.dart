class SafetyBackupInfo {
  const SafetyBackupInfo({
    required this.id,
    required this.createdAt,
    required this.workCount,
  });

  final String id;
  final DateTime createdAt;
  final int workCount;
}

abstract interface class SafetyBackupStore {
  Future<void> saveBackup(String json);

  Future<List<SafetyBackupInfo>> listBackups();

  Future<String> readBackup(String id);
}
