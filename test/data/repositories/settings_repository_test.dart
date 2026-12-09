import 'package:bookshelf/data/database/app_database.dart';
import 'package:bookshelf/data/repositories/drift_settings_repository.dart';
import 'package:drift/drift.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  late AppDatabase database;
  late DriftSettingsRepository repository;

  setUp(() {
    database = AppDatabase.forTesting();
    repository = DriftSettingsRepository(
      database,
      clock: () => DateTime.utc(2026, 12, 8),
      idGenerator: () => 'injected-id',
    );
  });
  tearDown(() => database.close());

  test('missing settings use offline defaults', () async {
    final settings = await repository.watchSettings().first;
    expect(settings, {
      'online_lookup_enabled': false,
      'source_open_library_enabled': true,
      'source_bnf_enabled': true,
    });
  });

  test('writes typed settings with injected identity and timestamp', () async {
    await repository.setBool('online_lookup_enabled', true);
    final row = await database.select(database.appSettings).getSingle();
    expect(row.id, 'injected-id');
    expect(row.key, 'online_lookup_enabled');
    expect(row.value, 'true');
    expect(row.createdAt, DateTime.utc(2026, 12, 8));
    expect(row.updatedAt, DateTime.utc(2026, 12, 8));
  });

  test('updates updated_at when a setting value changes', () async {
    await database
        .into(database.appSettings)
        .insert(
          AppSettingsCompanion.insert(
            key: 'enabled',
            value: 'false',
            createdAt: Value(DateTime.utc(2026, 12, 1)),
            updatedAt: Value(DateTime.utc(2026, 12, 1)),
          ),
        );
    await repository.setBool('enabled', true);
    final row = await database.select(database.appSettings).getSingle();
    expect(row.value, 'true');
    expect(row.updatedAt, DateTime.utc(2026, 12, 8));
  });

  test('unchanged value does not write or update timestamp', () async {
    await repository.setBool('enabled', true);
    await (database.update(
      database.appSettings,
    )..where((row) => row.key.equals('enabled'))).write(
      AppSettingsCompanion(updatedAt: Value(DateTime.utc(2026, 12, 7))),
    );
    await repository.setBool('enabled', true);
    expect(
      (await database.select(database.appSettings).getSingle()).updatedAt,
      DateTime.utc(2026, 12, 7),
    );
  });

  test('unknown keys are preserved', () async {
    await database
        .into(database.appSettings)
        .insert(
          AppSettingsCompanion.insert(key: 'future_setting', value: 'opaque'),
        );
    await repository.setBool('online_lookup_enabled', true);
    final row = await (database.select(
      database.appSettings,
    )..where((row) => row.key.equals('future_setting'))).getSingle();
    expect(row.value, 'opaque');
  });

  test('settings stream reacts to changes', () async {
    final values = <Map<String, bool>>[];
    final subscription = repository.watchSettings().listen(values.add);
    await Future<void>.delayed(Duration.zero);
    await repository.setBool('online_lookup_enabled', true);
    await Future<void>.delayed(Duration.zero);
    await subscription.cancel();
    expect(values, hasLength(2));
    expect(values.last['online_lookup_enabled'], isTrue);
  });
}
