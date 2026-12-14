import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:mood_tracker/data/local_database.dart';
import 'package:mood_tracker/data/local_fixtures.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

/// The SQLite implementation of the tests: sqflite_common_ffi on the
/// computer that runs `flutter test`, without a background isolate, so that
/// it also works inside `testWidgets`. The app on a phone uses the sqflite
/// plugin instead; the SQL is the same.
DatabaseFactory get testDatabaseFactory {
  sqfliteFfiInit();
  return databaseFactoryFfiNoIsolate;
}

/// A new, empty database for one test. With [fixtures], it starts with the
/// entries of `lib/data/local_fixtures.dart`.
///
/// By default it is a file of its own (in a temporary folder that is deleted
/// when the test ends), so that a test can close it and open it again, like
/// a restart of the app. Widget tests (`testWidgets`) pass [inMemory]: they
/// run in a fake clock, and opening a file needs real file-system work that
/// would never finish there.
Future<LocalDatabase> openTestDatabase({
  bool fixtures = false,
  bool inMemory = false,
}) async {
  final path = inMemory ? inMemoryDatabasePath : newTestDatabasePath();
  final database = await LocalDatabase.open(testDatabaseFactory, path);
  addTearDown(database.close);
  if (fixtures) await seedFixtures(database);
  return database;
}

/// A path for a database file in a new temporary folder, deleted when the
/// test ends.
String newTestDatabasePath() {
  final folder = Directory.systemTemp.createTempSync('mood_tracker_test');
  addTearDown(() => folder.deleteSync(recursive: true));
  return '${folder.path}/mood_tracker.db';
}

/// Opens the database at [path] again, as the app does after a restart.
Future<LocalDatabase> reopenTestDatabase(String path) async {
  final database = await LocalDatabase.open(testDatabaseFactory, path);
  addTearDown(database.close);
  return database;
}
