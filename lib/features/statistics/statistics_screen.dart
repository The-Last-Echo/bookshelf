import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/providers.dart';
import '../../core/strings.dart';
import '../../domain/models/library_item.dart';
import '../../domain/models/library_statistics.dart';

class StatisticsScreen extends ConsumerWidget {
  const StatisticsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final statistics = ref.watch(libraryStatisticsProvider);
    return Scaffold(
      appBar: AppBar(title: const Text(Strings.statistics)),
      body: statistics.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (error, stackTrace) => _StatisticsError(error: error),
        data: (value) => value.isEmpty
            ? const Center(child: Text(Strings.statisticsEmptyLibrary))
            : _StatisticsContent(statistics: value),
      ),
    );
  }
}

class _StatisticsError extends StatelessWidget {
  const _StatisticsError({required this.error});

  final Object error;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(Strings.statisticsLoadingFailed),
            const SizedBox(height: 8),
            ExpansionTile(
              title: const Text(Strings.backupTechnicalDetails),
              tilePadding: EdgeInsets.zero,
              children: [SelectableText(error.toString())],
            ),
          ],
        ),
      ),
    );
  }
}

class _StatisticsContent extends StatelessWidget {
  const _StatisticsContent({required this.statistics});

  final LibraryStatistics statistics;

  @override
  Widget build(BuildContext context) {
    final statusMaximum = statistics.statusCounts
        .map((item) => item.count)
        .fold(0, (current, count) => count > current ? count : current);
    final yearMaximum = statistics.finishedReadingsByYear
        .map((item) => item.count)
        .fold(0, (current, count) => count > current ? count : current);
    final genreMaximum = statistics.mostPresentGenres
        .map((item) => item.workCount)
        .fold(0, (current, count) => count > current ? count : current);
    final averageRating = statistics.averageRatingOutOfFive;
    final averageRatingText = averageRating == null
        ? Strings.noRating
        : Strings.statisticsRatingValue(
            averageRating,
            statistics.ratedWorkCount,
          );

    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        _StatisticsSection(
          title: Strings.statisticsLibrary,
          children: [
            Text(Strings.libraryBookCount(statistics.totalWorks)),
            const SizedBox(height: 12),
            Text(
              Strings.statisticsStatusDistribution,
              style: Theme.of(context).textTheme.titleMedium,
            ),
            const SizedBox(height: 8),
            for (final item in statistics.statusCounts)
              _StatisticsBar(
                label: _statusLabel(item.status),
                value: item.count,
                maximum: statusMaximum,
                valueText: Strings.libraryBookCount(item.count),
              ),
          ],
        ),
        _StatisticsSection(
          title: Strings.statisticsFinishedReadingsByYear,
          children: statistics.finishedReadingsByYear.isEmpty
              ? [const Text(Strings.statisticsNoFinishedReadings)]
              : [
                  for (final item in statistics.finishedReadingsByYear)
                    _StatisticsBar(
                      label:
                          item.year?.toString() ??
                          Strings.statisticsUnknownYear,
                      value: item.count,
                      maximum: yearMaximum,
                      valueText: Strings.statisticsFinishedReadingsValue(
                        item.count,
                      ),
                    ),
                ],
        ),
        _StatisticsSection(
          title: Strings.statisticsAverageRating,
          children: [Text(averageRatingText)],
        ),
        _StatisticsSection(
          title: Strings.statisticsPagesRead,
          children: [
            Text(
              Strings.statisticsPagesValue(
                statistics.pagesRead,
                statistics.readingsWithoutPageCount,
              ),
            ),
          ],
        ),
        _StatisticsSection(
          title: Strings.statisticsMostPresentGenres,
          children: statistics.mostPresentGenres.isEmpty
              ? [const Text(Strings.statisticsNoGenres)]
              : [
                  for (final item in statistics.mostPresentGenres)
                    _StatisticsBar(
                      label: item.name,
                      value: item.workCount,
                      maximum: genreMaximum,
                      valueText: Strings.libraryBookCount(item.workCount),
                    ),
                ],
        ),
        _StatisticsSection(
          title: Strings.statisticsLoanSection,
          children: [
            _LoanCount(
              label: Strings.statisticsLentLoans,
              count: statistics.ongoingLentLoans,
            ),
            _LoanCount(
              label: Strings.statisticsBorrowedLoans,
              count: statistics.ongoingBorrowedLoans,
            ),
            _LoanCount(
              label: Strings.statisticsOverdueLoans,
              count: statistics.overdueLoans,
            ),
          ],
        ),
      ],
    );
  }

  String _statusLabel(LibraryStatus status) => switch (status) {
    LibraryStatus.nonLu => Strings.statisticsStatusToRead,
    LibraryStatus.enCours => Strings.libraryStatusInProgress,
    LibraryStatus.lu => Strings.libraryStatusRead,
    LibraryStatus.abandonne => Strings.libraryStatusAbandoned,
  };
}

class _StatisticsSection extends StatelessWidget {
  const _StatisticsSection({required this.title, required this.children});

  final String title;
  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 24),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(title, style: Theme.of(context).textTheme.titleLarge),
          const SizedBox(height: 12),
          ...children,
        ],
      ),
    );
  }
}

class _StatisticsBar extends StatelessWidget {
  const _StatisticsBar({
    required this.label,
    required this.value,
    required this.maximum,
    required this.valueText,
  });

  final String label;
  final int value;
  final int maximum;
  final String valueText;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 5),
      child: Row(
        children: [
          Expanded(child: Text(label)),
          const SizedBox(width: 8),
          SizedBox(
            width: 88,
            child: LinearProgressIndicator(
              value: maximum == 0 ? 0 : value / maximum,
              color: colors.primary,
              backgroundColor: colors.surfaceContainerHighest,
            ),
          ),
          const SizedBox(width: 8),
          Text(valueText),
        ],
      ),
    );
  }
}

class _LoanCount extends StatelessWidget {
  const _LoanCount({required this.label, required this.count});

  final String label;
  final int count;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Row(
        children: [
          Expanded(child: Text(label)),
          Text(Strings.statisticsLoanValue(count)),
        ],
      ),
    );
  }
}
