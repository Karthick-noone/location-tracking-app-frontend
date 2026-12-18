import 'package:dio/dio.dart';
import 'package:path/path.dart' as p;
import 'package:sqflite/sqflite.dart';

/// SQLite queue of location points not yet uploaded.
class LocalQueue {
  static Database? _db;

  static Future<Database> get _database async {
    if (_db != null) return _db!;
    final path = p.join(await getDatabasesPath(), 'track_queue.db');
    _db = await openDatabase(path, version: 1, onCreate: (d, v) async {
      await d.execute('''
        CREATE TABLE points(
          id TEXT PRIMARY KEY,
          session_id INTEGER NOT NULL,
          lat REAL, lng REAL, accuracy REAL, speed REAL, heading REAL,
          is_mocked INTEGER,
          recorded_at TEXT NOT NULL
        )''');
    });
    return _db!;
  }

  static Future<void> insert(Map<String, Object?> row) async {
    final d = await _database;
    await d.insert('points', row, conflictAlgorithm: ConflictAlgorithm.ignore);
  }

  /// Oldest points of the oldest session (one session per upload batch).
  static Future<List<Map<String, Object?>>> take(int limit) async {
    final d = await _database;
    final first = await d.query('points', orderBy: 'recorded_at ASC', limit: 1);
    if (first.isEmpty) return [];
    return d.query(
      'points',
      where: 'session_id=?',
      whereArgs: [first.first['session_id']],
      orderBy: 'recorded_at ASC',
      limit: limit,
    );
  }

  static Future<void> delete(List<String> ids) async {
    if (ids.isEmpty) return;
    final d = await _database;
    await d.delete('points',
        where: 'id IN (${ids.map((_) => '?').join(',')})', whereArgs: ids);
  }

  static Future<int> count() async {
    final d = await _database;
    return Sqflite.firstIntValue(await d.rawQuery('SELECT COUNT(*) FROM points')) ?? 0;
  }
}

bool _flushBusy = false;

/// Uploads queued points in batches. Returns true when the queue is empty.
/// Failed uploads stay queued and are retried later.
Future<bool> flushQueue(Dio dio) async {
  if (_flushBusy) return false;
  _flushBusy = true;
  try {
    while (true) {
      final rows = await LocalQueue.take(100);
      if (rows.isEmpty) return true;
      final ids = rows.map((r) => r['id'] as String).toList();
      final pts = rows
          .map((r) => {
                'id': r['id'],
                'lat': r['lat'],
                'lng': r['lng'],
                'accuracy': r['accuracy'],
                'speed': r['speed'],
                'heading': r['heading'],
                'is_mocked': r['is_mocked'] == 1,
                'recorded_at': r['recorded_at'],
              })
          .toList();
      try {
        await dio.post('/location/batch',
            data: {'session_id': rows.first['session_id'], 'points': pts});
        await LocalQueue.delete(ids);
      } on DioException catch (e) {
        final c = e.response?.statusCode;
        if (c == 400 || c == 403) {
          // Server will never accept these (foreign / invalid). Drop them.
          await LocalQueue.delete(ids);
          continue;
        }
        return false; // network or server problem: keep queued
      }
    }
  } finally {
    _flushBusy = false;
  }
}
