import '../models/appearance.dart';

abstract interface class AppearanceSettingsRepository {
  Stream<Appearance> watchAppearance();
  Future<void> setAppearance(Appearance appearance);
}
