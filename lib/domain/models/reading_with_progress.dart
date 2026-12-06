import 'reading.dart';
import 'reading_progress_entry.dart';

class ReadingWithProgress {
  ReadingWithProgress({
    required this.reading,
    required this.latestProgress,
    required this.pageCount,
  }) : progressPercent = calculateProgressPercent(
         currentPage: latestProgress?.currentPage,
         pageCount: pageCount,
       );

  final Reading reading;
  final ReadingProgressEntry? latestProgress;
  final int? pageCount;
  final double? progressPercent;
}

double? calculateProgressPercent({
  required int? currentPage,
  required int? pageCount,
}) {
  if (currentPage == null ||
      currentPage < 0 ||
      pageCount == null ||
      pageCount <= 0) {
    return null;
  }
  return (currentPage * 100 / pageCount).clamp(0, 100).toDouble();
}
