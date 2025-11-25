import 'package:drift/drift.dart';

class VideosTable extends Table {
  TextColumn get videoId => text()();
  TextColumn get title => text()();
  TextColumn get description => text().nullable()();
  TextColumn get thumbnailUrl => text()();
  TextColumn get channelId => text()();
  DateTimeColumn get publishedAt => dateTime()();
  IntColumn get durationSeconds => integer().nullable()();
  DateTimeColumn get cachedAt => dateTime().withDefault(currentDateAndTime)();
  DateTimeColumn get updatedAt => dateTime().withDefault(currentDateAndTime)();

  @override
  Set<Column> get primaryKey => {videoId};
}

