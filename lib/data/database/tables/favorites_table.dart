import 'package:drift/drift.dart';

class FavoritesTable extends Table {
  TextColumn get id => text()();
  TextColumn get userId => text()();
  TextColumn get videoId => text()();
  BoolColumn get synced => boolean().withDefault(const Constant(false))();
  DateTimeColumn get createdAt => dateTime().withDefault(currentDateAndTime)();

  @override
  Set<Column> get primaryKey => {id};
}

