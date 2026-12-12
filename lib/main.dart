import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:go_router/go_router.dart';

import 'core/strings.dart';
import 'features/add_book/add_book_screen.dart';
import 'features/add_book/online_book_search_screen.dart';
import 'features/book_detail/book_detail_screen.dart';
import 'features/library/library_screen.dart';
import 'features/library/collections_screen.dart';
import 'features/settings/backup_screen.dart';
import 'features/settings/settings_screen.dart';
import 'features/settings/online_sources_screen.dart';

void main() {
  runApp(const ProviderScope(child: BookshelfApp()));
}

class BookshelfApp extends StatefulWidget {
  const BookshelfApp({super.key});

  @override
  State<BookshelfApp> createState() => _BookshelfAppState();
}

class _BookshelfAppState extends State<BookshelfApp> {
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
                icon: Icon(Icons.bar_chart),
                label: Strings.statistics,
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
                path: '/statistics',
                builder: (context, state) =>
                    const _EmptyPage(title: Strings.statistics),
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
    return MaterialApp.router(
      title: Strings.appTitle,
      locale: const Locale('fr'),
      supportedLocales: const [Locale('fr')],
      localizationsDelegates: GlobalMaterialLocalizations.delegates,
      theme: ThemeData(
        colorScheme: ColorScheme.fromSeed(
          seedColor: Colors.brown,
          brightness: Brightness.light,
        ),
        useMaterial3: true,
      ),
      darkTheme: ThemeData(
        colorScheme: ColorScheme.fromSeed(
          seedColor: Colors.brown,
          brightness: Brightness.dark,
        ),
        useMaterial3: true,
      ),
      themeMode: ThemeMode.system,
      routerConfig: _router,
    );
  }
}

class _EmptyPage extends StatelessWidget {
  const _EmptyPage({required this.title});

  final String title;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: Text(title)),
      body: const SizedBox.expand(),
    );
  }
}
