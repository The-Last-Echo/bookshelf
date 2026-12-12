import 'package:bookshelf/data/database/app_database.dart';
import 'package:bookshelf/data/repositories/drift_settings_repository.dart';
import 'package:bookshelf/domain/models/appearance.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  late AppDatabase database;
  late DriftSettingsRepository repository;

  setUp(() {
    database = AppDatabase.forTesting();
    repository = DriftSettingsRepository(
      database,
      clock: () => DateTime.utc(2026, 12, 12),
      idGenerator: () => 'appearance-id',
    );
  });

  tearDown(() => database.close());

  test('appearance defaults to system', () async {
    expect(await repository.watchAppearance().first, Appearance.system);
  });

  test('appearance writes and reads back the selected value', () async {
    await repository.setAppearance(Appearance.dark);

    expect(await repository.watchAppearance().first, Appearance.dark);
    final stored = await database.select(database.appSettings).getSingle();
    expect(stored.key, 'appearance');
    expect(stored.value, 'dark');
  });

  test('unknown stored appearance is read as system', () async {
    await database
        .into(database.appSettings)
        .insert(
          AppSettingsCompanion.insert(key: 'appearance', value: 'future-mode'),
        );

    expect(await repository.watchAppearance().first, Appearance.system);
  });

  test('appearance updates are emitted by the settings stream', () async {
    final values = <Appearance>[];
    final subscription = repository.watchAppearance().listen(values.add);
    await Future<void>.delayed(Duration.zero);
    await repository.setAppearance(Appearance.light);
    await Future<void>.delayed(Duration.zero);
    await subscription.cancel();

    expect(values, [Appearance.system, Appearance.light]);
  });
}
