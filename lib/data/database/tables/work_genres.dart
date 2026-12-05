part of '../app_database.dart';

@TableIndex(name: 'work_genres_deleted_at_idx', columns: {#deletedAt})
@DataClassName('WorkGenreRow')
class WorkGenres extends CommonTable {
  TextColumn get workId => text()();

  TextColumn get genreId => text()();

  @override
  List<String> get customConstraints => [
    'FOREIGN KEY (work_id) REFERENCES works (id)',
    'FOREIGN KEY (genre_id) REFERENCES genres (id)',
  ];
}
