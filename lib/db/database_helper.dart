import 'package:path/path.dart' as p;
import 'package:sqflite/sqflite.dart';

import '../models/study_models.dart';

class DatabaseHelper {
  DatabaseHelper._internal();
  static final DatabaseHelper instance = DatabaseHelper._internal();

  static Database? _database;

  Future<Database> get database async {
    if (_database != null) {
      return _database!;
    }
    _database = await _initDatabase();
    return _database!;
  }

  Future<Database> _initDatabase() async {
    final String dbPath = await getDatabasesPath();
    final String path = p.join(dbPath, 'study_tracker.db');

    return openDatabase(
      path,
      version: 1,
      onCreate: (Database db, int version) async {
        await db.execute('''
          CREATE TABLE timetable_slots (
            id INTEGER PRIMARY KEY AUTOINCREMENT,
            day_of_week TEXT NOT NULL,
            subject_code TEXT NOT NULL,
            subject_name TEXT NOT NULL,
            start_time TEXT NOT NULL,
            end_time TEXT NOT NULL,
            is_extra INTEGER NOT NULL DEFAULT 0,
            extra_date TEXT
          )
        ''');

        await db.execute('''
          CREATE TABLE attendance_records (
            id INTEGER PRIMARY KEY AUTOINCREMENT,
            slot_id INTEGER NOT NULL,
            date TEXT NOT NULL,
            status TEXT NOT NULL,
            UNIQUE(slot_id, date)
          )
        ''');

        await db.execute('''
          CREATE TABLE holidays (
            date TEXT PRIMARY KEY
          )
        ''');

        await db.execute('''
          CREATE TABLE syllabus_items (
            id INTEGER PRIMARY KEY AUTOINCREMENT,
            semester INTEGER NOT NULL,
            subject_code TEXT NOT NULL,
            subject_name TEXT NOT NULL,
            module_name TEXT NOT NULL,
            topic_title TEXT NOT NULL,
            is_completed INTEGER NOT NULL DEFAULT 0,
            is_pyq INTEGER NOT NULL DEFAULT 0
          )
        ''');

        await db.execute('''
          CREATE TABLE tasks (
            id INTEGER PRIMARY KEY AUTOINCREMENT,
            title TEXT NOT NULL,
            type TEXT NOT NULL,
            subject_code TEXT,
            date TEXT NOT NULL,
            start_time TEXT,
            end_time TEXT,
            status TEXT NOT NULL DEFAULT 'process'
          )
        ''');

        await db.execute('''
          CREATE TABLE focus_sessions (
            id INTEGER PRIMARY KEY AUTOINCREMENT,
            date TEXT NOT NULL,
            duration_seconds INTEGER NOT NULL,
            mode TEXT NOT NULL
          )
        ''');
      },
    );
  }

  // ---- Anti-spam Attendance Upsert ----
  Future<void> markAttendance({
    required int slotId,
    required String date,
    required String status,
  }) async {
    final Database db = await database;
    await db.insert(
      'attendance_records',
      <String, Object?>{
        'slot_id': slotId,
        'date': date,
        'status': status,
      },
      conflictAlgorithm: ConflictAlgorithm.replace,
    );
  }

  // ---- Holidays (with Undo) ----
  Future<void> setHoliday(String date, bool isHoliday) async {
    final Database db = await database;
    if (isHoliday) {
      await db.insert(
        'holidays',
        <String, Object?>{'date': date},
        conflictAlgorithm: ConflictAlgorithm.ignore,
      );
    } else {
      await db.delete(
        'holidays',
        where: 'date = ?',
        whereArgs: <Object?>[date],
      );
    }
  }

  Future<bool> isHoliday(String date) async {
    final Database db = await database;
    final List> rows = await db.query(
      'holidays',
      where: 'date = ?',
      whereArgs: <Object?>[date],
      limit: 1,
    );
    return rows.isNotEmpty;
  }

  // ---- Attendance Math (Overall & Monthly) ----
  Future<AttendanceSummary> getOverallAttendance() async {
    final Database db = await database;
    final List> rows = await db.query('attendance_records');
    int attended = 0;
    for (final Map<String, Object?> row in rows) {
      if (row['status'] == 'present') {
        attended++;
      }
    }
    return AttendanceSummary(attended: attended, total: rows.length);
  }

  Future<AttendanceSummary> getMonthlyAttendance(String yearMonth) async {
    // yearMonth format: 'YYYY-MM'
    final Database db = await database;
    final List> rows = await db.query(
      'attendance_records',
      where: 'date LIKE ?',
      whereArgs: <Object?>['$yearMonth%'],
    );
    int attended = 0;
    for (final Map<String, Object?> row in rows) {
      if (row['status'] == 'present') {
        attended++;
      }
    }
    return AttendanceSummary(attended: attended, total: rows.length);
  }

  // ---- Focus Hours Math ----
  Future<int> getFocusSecondsForDate(String date) async {
    final Database db = await database;
    final List> rows = await db.query(
      'focus_sessions',
      columns: <String>['duration_seconds'],
      where: 'date = ?',
      whereArgs: <Object?>[date],
    );
    int total = 0;
    for (final Map<String, Object?> row in rows) {
      total += (row['duration_seconds'] as int? ?? 0);
    }
    return total;
  }
}
