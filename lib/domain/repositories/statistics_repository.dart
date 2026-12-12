import '../models/library_statistics.dart';

abstract interface class StatisticsRepository {
  Stream<StatisticsSnapshot> watchStatisticsSnapshot();
}
