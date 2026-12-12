import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../data/database/app_database.dart';
import '../data/backup/backup_service.dart';
import '../data/backup/file_picker_backup_gateway.dart';
import '../data/backup/path_safety_backup_store.dart';
import '../domain/backup/backup_file_gateway.dart';
import '../domain/backup/safety_backup_store.dart';
import '../data/repositories/drift_loan_repository.dart';
import '../data/repositories/drift_collection_repository.dart';
import '../data/repositories/drift_reading_repository.dart';
import '../data/repositories/drift_statistics_repository.dart';
import '../data/repositories/drift_work_repository.dart';
import '../domain/models/library_item.dart';
import '../domain/models/library_query.dart';
import '../domain/models/collection.dart';
import '../domain/models/loan.dart';
import '../domain/models/reading_with_progress.dart';
import '../domain/models/work.dart';
import '../domain/models/work_detail.dart';
import '../domain/repositories/loan_repository.dart';
import '../domain/repositories/collection_repository.dart';
import '../domain/repositories/reading_repository.dart';
import '../domain/repositories/statistics_repository.dart';
import '../domain/models/library_statistics.dart';
import '../domain/models/appearance.dart';
import '../domain/repositories/appearance_settings_repository.dart';
import '../domain/repositories/work_repository.dart';
import '../domain/repositories/settings_repository.dart';
import '../domain/models/online_access_policy.dart';
import '../data/repositories/drift_settings_repository.dart';
import 'app_info.dart';
import '../data/online/http_fetcher.dart';
import '../data/online/host_rate_limiter.dart';
import '../data/online/open_library_source.dart';
import '../data/online/bnf_source.dart';
import '../domain/services/book_lookup_service.dart';

final appDatabaseProvider = Provider<AppDatabase>((ref) {
  final database = AppDatabase();
  ref.onDispose(database.close);
  return database;
});

final settingsRepositoryProvider = Provider<SettingsRepository>(
  (ref) => DriftSettingsRepository(
    ref.watch(appDatabaseProvider),
    clock: ref.watch(clockProvider),
  ),
);

final settingsProvider = StreamProvider<Map<String, bool>>(
  (ref) => ref.watch(settingsRepositoryProvider).watchSettings(),
);

final appearanceSettingsRepositoryProvider =
    Provider<AppearanceSettingsRepository>(
      (ref) => DriftSettingsRepository(
        ref.watch(appDatabaseProvider),
        clock: ref.watch(clockProvider),
      ),
    );

final appearanceProvider = StreamProvider<Appearance>(
  (ref) =>
      ref.watch(appearanceSettingsRepositoryProvider).watchAppearance(),
);

final onlineAccessPolicyProvider = Provider<OnlineAccessPolicy>((ref) {
  final settings =
      ref.watch(settingsProvider).value ?? DriftSettingsRepository.defaults;
  return OnlineAccessPolicy(
    onlineLookupEnabled: settings['online_lookup_enabled'] ?? false,
    sourceSettings: settings,
  );
});

final httpFetcherProvider = Provider<HttpFetcher>((ref) {
  final fetcher = IoHttpFetcher(userAgent: bookshelfUserAgent(appVersion));
  ref.onDispose(fetcher.close);
  return fetcher;
});

final hostRateLimiterProvider = Provider<HostRateLimiter>(
  (ref) => HostRateLimiter(clock: ref.watch(clockProvider)),
);

final openLibrarySourceProvider = Provider<OpenLibrarySource>(
  (ref) => OpenLibrarySource(
    ref.watch(httpFetcherProvider),
    ref.watch(hostRateLimiterProvider),
    ref.watch(onlineAccessPolicyProvider),
  ),
);

final bnfSourceProvider = Provider<BnfSource>(
  (ref) => BnfSource(
    ref.watch(httpFetcherProvider),
    ref.watch(hostRateLimiterProvider),
    ref.watch(onlineAccessPolicyProvider),
  ),
);

final bookLookupServiceProvider = Provider<BookLookupService>(
  (ref) => BookLookupService(
    openLibrary: ref.watch(openLibrarySourceProvider),
    bnf: ref.watch(bnfSourceProvider),
    policy: ref.watch(onlineAccessPolicyProvider),
  ),
);

final clockProvider = Provider<DateTime Function()>((ref) => DateTime.now);

final backupServiceProvider = Provider<BackupService>((ref) {
  return BackupService(
    ref.watch(appDatabaseProvider),
    clock: ref.watch(clockProvider),
  );
});

final backupFileGatewayProvider = Provider<BackupFileGateway>((ref) {
  return FilePickerBackupGateway();
});

final safetyBackupStoreProvider = Provider<SafetyBackupStore>((ref) {
  return PathSafetyBackupStore(clock: ref.watch(clockProvider));
});

final safetyBackupsProvider = FutureProvider<List<SafetyBackupInfo>>((ref) {
  return ref.watch(safetyBackupStoreProvider).listBackups();
});

final workRepositoryProvider = Provider<WorkRepository>((ref) {
  return DriftWorkRepository(
    ref.watch(appDatabaseProvider),
    clock: ref.watch(clockProvider),
  );
});

final readingRepositoryProvider = Provider<ReadingRepository>((ref) {
  return DriftReadingRepository(
    ref.watch(appDatabaseProvider),
    clock: ref.watch(clockProvider),
  );
});

final statisticsRepositoryProvider = Provider<StatisticsRepository>((ref) {
  return DriftStatisticsRepository(ref.watch(appDatabaseProvider));
});

final libraryStatisticsProvider = StreamProvider<LibraryStatistics>((ref) {
  final clock = ref.watch(clockProvider);
  return ref
      .watch(statisticsRepositoryProvider)
      .watchStatisticsSnapshot()
      .map((snapshot) => calculateLibraryStatistics(snapshot, today: clock()));
});

final loanRepositoryProvider = Provider<LoanRepository>((ref) {
  return DriftLoanRepository(
    ref.watch(appDatabaseProvider),
    clock: ref.watch(clockProvider),
  );
});

final collectionRepositoryProvider = Provider<CollectionRepository>((ref) {
  return DriftCollectionRepository(
    ref.watch(appDatabaseProvider),
    clock: ref.watch(clockProvider),
  );
});

final watchCollectionsProvider = StreamProvider<List<CollectionSummary>>((ref) {
  return ref.watch(collectionRepositoryProvider).watchCollections();
});

final watchCollectionsForWorkProvider =
    StreamProvider.family<List<Collection>, String>((ref, workId) {
      return ref
          .watch(collectionRepositoryProvider)
          .watchCollectionsForWork(workId);
    });

final watchLoansForWorkProvider = StreamProvider.family<List<Loan>, String>((
  ref,
  workId,
) {
  return ref.watch(loanRepositoryProvider).watchLoansForWork(workId);
});

final previousPersonNamesProvider = FutureProvider<List<String>>((ref) {
  return ref.watch(loanRepositoryProvider).previousPersonNames();
});

final watchReadingsProvider =
    StreamProvider.family<List<ReadingWithProgress>, String>((ref, workId) {
      return ref.watch(readingRepositoryProvider).watchReadings(workId);
    });

final watchWorksProvider = StreamProvider<List<Work>>((ref) {
  return ref.watch(workRepositoryProvider).watchWorks();
});

final watchLibraryItemsProvider = StreamProvider<List<LibraryItem>>((ref) {
  return ref.watch(workRepositoryProvider).watchLibraryItems();
});

class LibraryQueryController extends Notifier<LibraryQuery> {
  @override
  LibraryQuery build() => LibraryQuery();

  void update(LibraryQuery query) => state = query;

  void reset() => state = LibraryQuery();

  void resetFilters() =>
      state = LibraryQuery(text: state.text, sort: state.sort);
}

final libraryQueryProvider =
    NotifierProvider<LibraryQueryController, LibraryQuery>(
      LibraryQueryController.new,
    );

final filteredLibraryItemsProvider = Provider<AsyncValue<List<LibraryItem>>>((
  ref,
) {
  final query = ref.watch(libraryQueryProvider);
  return ref
      .watch(watchLibraryItemsProvider)
      .whenData((items) => filterAndSortLibraryItems(items, query));
});

final searchWorksProvider = FutureProvider.family<List<Work>, String>((
  ref,
  query,
) {
  return ref.watch(workRepositoryProvider).searchWorks(query);
});

final watchWorkProvider = StreamProvider.family<WorkDetail?, String>((ref, id) {
  return ref.watch(workRepositoryProvider).watchWork(id);
});
