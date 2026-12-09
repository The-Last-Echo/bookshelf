part of '../app_database.dart';

@DataClassName('AppSetting')
class AppSettings extends CommonTable {
  TextColumn get key => text().unique()();
  TextColumn get value => text()();
}
