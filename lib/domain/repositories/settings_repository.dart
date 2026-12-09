abstract interface class SettingsRepository {
  Stream<Map<String, bool>> watchSettings();
  Future<void> setBool(String key, bool value);
}
