import 'dart:convert';
import 'dart:math';

import 'package:path/path.dart' as path;
import 'package:sqflite/sqflite.dart';

class LocalStore {
  static final instance = LocalStore();
  late final Future<Database> database = _open();

  Future<Database> _open() async {
    return openDatabase(
      path.join(await getDatabasesPath(), 'orange_scout.db'),
      version: 1,
      onConfigure: (db) => db.execute('PRAGMA foreign_keys = ON'),
      onCreate: (db, _) async {
        await db.execute(
            'CREATE TABLE teams(id INTEGER PRIMARY KEY AUTOINCREMENT, name TEXT NOT NULL, abbreviation TEXT NOT NULL, logo TEXT)');
        await db.execute(
            'CREATE TABLE players(id INTEGER PRIMARY KEY AUTOINCREMENT, team_id INTEGER NOT NULL REFERENCES teams(id) ON DELETE CASCADE, name TEXT NOT NULL, jersey TEXT NOT NULL, UNIQUE(team_id, jersey))');
        await db.execute(
            'CREATE TABLE matches(id INTEGER PRIMARY KEY AUTOINCREMENT, sync_id TEXT NOT NULL UNIQUE, data TEXT NOT NULL, finished INTEGER NOT NULL, synced INTEGER NOT NULL DEFAULT 0)');
      },
    );
  }

  static Map<String, dynamic> decodeMatch(Map<String, Object?> row) =>
      jsonDecode(row['data'] as String) as Map<String, dynamic>;

  static String newSyncId() {
    final random = Random.secure();
    return List.generate(
            16, (_) => random.nextInt(256).toRadixString(16).padLeft(2, '0'))
        .join();
  }
}
