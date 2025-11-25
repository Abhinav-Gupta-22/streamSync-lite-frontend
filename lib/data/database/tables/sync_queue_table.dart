import 'package:drift/drift.dart';

enum SyncAction {
  saveProgress,
  toggleFavorite,
  deleteNotification,
  markNotificationRead,
}

class SyncQueueTable extends Table {
  TextColumn get id => text()();
  TextColumn get action => text()(); // SyncAction as string
  TextColumn get data => text()(); // JSON string of action data
  IntColumn get retryCount => integer().withDefault(const Constant(0))();
  DateTimeColumn get createdAt => dateTime().withDefault(currentDateAndTime)();
  DateTimeColumn get lastRetryAt => dateTime().nullable()();

  @override
  Set<Column> get primaryKey => {id};
}

