import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:go_router/go_router.dart';

import 'core/strings.dart';
import 'core/providers.dart';
import 'core/theme/app_theme.dart';
import 'domain/models/appearance.dart';
import 'features/add_book/add_book_screen.dart';
import 'features/add_book/online_book_search_screen.dart';
import 'features/book_detail/book_detail_screen.dart';
import 'features/library/library_screen.dart';
import 'features/library/collections_screen.dart';
import 'features/settings/backup_screen.dart';
import 'features/settings/settings_screen.dart';
import 'features/settings/online_sources_screen.dart';
import 'features/statistics/statistics_screen.dart';

void main() {
  runApp(const ProviderScope(child: BookshelfApp()));
}

class BookshelfApp extends ConsumerStatefulWidget {
  const BookshelfApp({super.key});

  @override
  ConsumerState<BookshelfApp> createState() => _BookshelfAppState();
}

class _BookshelfAppState extends ConsumerState<BookshelfApp> {
  late final GoRouter _router = GoRouter(
    initialLocation: '/library',
    routes: [
      StatefulShellRoute.indexedStack(
        builder: (context, state, navigationShell) => Scaffold(
          body: navigationShell,
          bottomNavigationBar: NavigationBar(
            selectedIndex: navigationShell.currentIndex,
            onDestinationSelected: navigationShell.goBranch,
            destinations: const [
              NavigationDestination(
                icon: Icon(Icons.book_outlined),
                label: Strings.library,
              ),
              NavigationDestination(
                icon: Icon(Icons.settings_outlined),
                label: Strings.settings,
              ),
            ],
          ),
        ),
        branches: [
          StatefulShellBranch(
            routes: [
              GoRoute(
                path: '/library',
                builder: (context, state) => const LibraryScreen(),
                routes: [
                  GoRoute(
                    path: 'statistics',
                    builder: (context, state) => const StatisticsScreen(),
                  ),
                  GoRoute(
                    path: 'collections',
                    builder: (context, state) => const CollectionsScreen(),
                    routes: [
                      GoRoute(
                        path: ':collectionId',
                        builder: (context, state) => CollectionDetailScreen(
                          collectionId: state.pathParameters['collectionId']!,
                        ),
                      ),
                    ],
                  ),
                  GoRoute(
                    path: 'add',
                    builder: (context, state) => const AddBookScreen(),
                    routes: [
                      GoRoute(
                        path: 'online-search',
                        builder: (context, state) =>
                            const OnlineBookSearchScreen(),
                      ),
                    ],
                  ),
                  GoRoute(
                    path: ':workId',
                    builder: (context, state) => BookDetailScreen(
                      workId: state.pathParameters['workId']!,
                    ),
                    routes: [
                      GoRoute(
                        path: 'edit',
                        builder: (context, state) => AddBookScreen(
                          editWorkId: state.pathParameters['workId']!,
                        ),
                      ),
                      GoRoute(
                        path: 'add-edition',
                        builder: (context, state) => AddBookScreen(
                          editionWorkId: state.pathParameters['workId']!,
                        ),
                      ),
                      GoRoute(
                        path: 'editions/:editionId/edit',
                        builder: (context, state) => AddBookScreen(
                          editionWorkId: state.pathParameters['workId']!,
                          editEditionId: state.pathParameters['editionId']!,
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ],
          ),
          StatefulShellBranch(
            routes: [
              GoRoute(
                path: '/settings',
                builder: (context, state) => const SettingsScreen(),
                routes: [
                  GoRoute(
                    path: 'backup',
                    builder: (context, state) => const BackupScreen(),
                  ),
                  GoRoute(
                    path: 'online-sources',
                    builder: (context, state) => const OnlineSourcesScreen(),
                  ),
                ],
              ),
            ],
          ),
        ],
      ),
    ],
  );

  @override
  void dispose() {
    _router.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final appearance = ref.watch(appearanceProvider);
    return appearance.when(
      data: _buildApplication,
      loading: () => ColoredBox(color: _loadingSurfaceColor()),
      error: (error, stackTrace) => MaterialApp(
        home: Scaffold(
          body: Center(
            child: Text('Impossible de charger les réglages : $error'),
          ),
        ),
      ),
    );
  }

  Widget _buildApplication(Appearance appearance) {
    return MaterialApp.router(
      title: Strings.appTitle,
      locale: const Locale('fr'),
      supportedLocales: const [Locale('fr')],
      localizationsDelegates: GlobalMaterialLocalizations.delegates,
      theme: lightAppTheme,
      darkTheme: darkAppTheme,
      themeMode: themeModeForAppearance(appearance),
      routerConfig: _router,
    );
  }
}

Color _loadingSurfaceColor() =>
    (WidgetsBinding.instance.platformDispatcher.platformBrightness ==
                Brightness.dark
            ? darkAppTheme
            : lightAppTheme)
        .colorScheme
        .surface;
