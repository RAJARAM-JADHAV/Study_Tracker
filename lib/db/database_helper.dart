import 'package:intl/intl.dart';
import 'package:path/path.dart' as p;
import 'package:sqflite/sqflite.dart';

import '../models/study_models.dart';

typedef SlotStatusMap = Map<int, String>;
typedef OverrideMap = Map<int, LectureOverride>;
typedef JsonMap = Map<String, dynamic>;
typedef DbRow = Map<String, Object?>;
typedef DbRowList = List<DbRow>;

class DailyFocusTotal {
  final String date; // 'YYYY-MM-DD'
  final String shortLabel; // 'M', 'T', etc.
  final int seconds;

  const DailyFocusTotal({
    required this.date,
    required this.shortLabel,
    required this.seconds,
  });
}

class DatabaseStats {
  final int activeLectures;
  final int attendanceRecords;
  final int monthlyReports;
  final int syllabusTopics;
  final int tasks;
  final int focusSessions;

  const DatabaseStats({
    required this.activeLectures,
    required this.attendanceRecords,
    required this.monthlyReports,
    required this.syllabusTopics,
    required this.tasks,
    required this.focusSessions,
  });
}

class ExamSeedRow {
  final String examName;
  final String date; // 'YYYY-MM-DD'
  final String subjectName;
  final String startTime; // 'HH:mm'
  final String endTime; // 'HH:mm'

  const ExamSeedRow({
    required this.examName,
    required this.date,
    required this.subjectName,
    required this.startTime,
    required this.endTime,
  });
}

class ExamImportOutcome {
  final int examDaysMarked;
  final List<TaskItem> createdTasks;

  const ExamImportOutcome({
    required this.examDaysMarked,
    required this.createdTasks,
  });
}

class DatabaseHelper {
  DatabaseHelper._internal();
  static final DatabaseHelper instance = DatabaseHelper._internal();

  static const Map<String, List<String>> _tableColumns = {
    'timetable_slots': [
      'id',
      'day_of_week',
      'subject_code',
      'subject_name',
      'start_time',
      'end_time',
      'is_extra',
      'extra_date',
      'is_active',
    ],
    'lecture_overrides': [
      'slot_id',
      'date',
      'subject_code',
      'subject_name',
    ],
    'attendance_records': [
      'id',
      'slot_id',
      'date',
      'status',
      'subject_code',
      'subject_name',
      'start_time',
      'end_time',
    ],
    'holidays': ['date'],
    'day_statuses': ['date', 'status'],
    'monthly_reports': [
      'year_month',
      'attended',
      'total',
      'holiday_days',
      'exam_days',
      'absent_days',
      'subject_breakdown_json',
      'updated_at',
    ],
    'syllabus_items': [
      'id',
      'semester',
      'subject_code',
      'subject_name',
      'module_name',
      'topic_title',
      'is_completed',
      'is_pyq',
    ],
    'tasks': [
      'id',
      'title',
      'type',
      'subject_code',
      'date',
      'start_time',
      'end_time',
      'status',
    ],
    'focus_sessions': [
      'id',
      'date',
      'duration_seconds',
      'mode',
    ],
  };

  static Database? _database;

  Future<Database> get database async {
    if (_database != null) {
      return _database!;
    }
    _database = await _initDatabase();
    return _database!;
  }

  Future<Database> _initDatabase() async {
    final dbPath = await getDatabasesPath();
    final path = p.join(dbPath, 'study_tracker.db');

    return openDatabase(
      path,
      version: 3,
      onCreate: (Database db, int version) async {
        await db.execute('''
          CREATE TABLE timetable_slots (
            id INTEGER PRIMARY KEY AUTOINCREMENT,
            day_of_week TEXT NOT NULL,
            subject_code TEXT NOT NULL DEFAULT '',
            subject_name TEXT NOT NULL,
            start_time TEXT NOT NULL,
            end_time TEXT NOT NULL,
            is_extra INTEGER NOT NULL DEFAULT 0,
            extra_date TEXT,
            is_active INTEGER NOT NULL DEFAULT 1
          )
        ''');

        await db.execute('''
          CREATE TABLE lecture_overrides (
            slot_id INTEGER NOT NULL,
            date TEXT NOT NULL,
            subject_code TEXT NOT NULL DEFAULT '',
            subject_name TEXT NOT NULL,
            PRIMARY KEY (slot_id, date)
          )
        ''');

        await db.execute('''
          CREATE TABLE attendance_records (
            id INTEGER PRIMARY KEY AUTOINCREMENT,
            slot_id INTEGER NOT NULL,
            date TEXT NOT NULL,
            status TEXT NOT NULL,
            subject_code TEXT NOT NULL DEFAULT '',
            subject_name TEXT NOT NULL DEFAULT '',
            start_time TEXT NOT NULL DEFAULT '',
            end_time TEXT NOT NULL DEFAULT '',
            UNIQUE(slot_id, date)
          )
        ''');

        await db.execute('''
          CREATE TABLE holidays (
            date TEXT PRIMARY KEY
          )
        ''');

        await db.execute('''
          CREATE TABLE day_statuses (
            date TEXT PRIMARY KEY,
            status TEXT NOT NULL
          )
        ''');

        await db.execute('''
          CREATE TABLE monthly_reports (
            year_month TEXT PRIMARY KEY,
            attended INTEGER NOT NULL DEFAULT 0,
            total INTEGER NOT NULL DEFAULT 0,
            holiday_days INTEGER NOT NULL DEFAULT 0,
            exam_days INTEGER NOT NULL DEFAULT 0,
            absent_days INTEGER NOT NULL DEFAULT 0,
            subject_breakdown_json TEXT NOT NULL DEFAULT '[]',
            updated_at TEXT NOT NULL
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
      onUpgrade: (Database db, int oldVersion, int newVersion) async {
        if (oldVersion < 2) {
          await _safeExecute(
            db,
            'ALTER TABLE timetable_slots ADD COLUMN is_active INTEGER NOT NULL DEFAULT 1',
          );
          await _safeExecute(
            db,
            "ALTER TABLE attendance_records ADD COLUMN subject_code TEXT NOT NULL DEFAULT ''",
          );
          await _safeExecute(
            db,
            "ALTER TABLE attendance_records ADD COLUMN subject_name TEXT NOT NULL DEFAULT ''",
          );
          await _safeExecute(
            db,
            "ALTER TABLE attendance_records ADD COLUMN start_time TEXT NOT NULL DEFAULT ''",
          );
          await _safeExecute(
            db,
            "ALTER TABLE attendance_records ADD COLUMN end_time TEXT NOT NULL DEFAULT ''",
          );

          await db.execute('''
            CREATE TABLE IF NOT EXISTS day_statuses (
              date TEXT PRIMARY KEY,
              status TEXT NOT NULL
            )
          ''');

          await db.execute('''
            CREATE TABLE IF NOT EXISTS monthly_reports (
              year_month TEXT PRIMARY KEY,
              attended INTEGER NOT NULL DEFAULT 0,
              total INTEGER NOT NULL DEFAULT 0,
              holiday_days INTEGER NOT NULL DEFAULT 0,
              exam_days INTEGER NOT NULL DEFAULT 0,
              absent_days INTEGER NOT NULL DEFAULT 0,
              subject_breakdown_json TEXT NOT NULL DEFAULT '[]',
              updated_at TEXT NOT NULL
            )
          ''');

          await _safeExecute(
            db,
            "INSERT OR IGNORE INTO day_statuses (date, status) SELECT date, 'holiday' FROM holidays",
          );

          await _safeExecute(db, '''
            UPDATE attendance_records
            SET
              subject_code = COALESCE((SELECT subject_code FROM timetable_slots WHERE timetable_slots.id = attendance_records.slot_id), ''),
              subject_name = COALESCE((SELECT subject_name FROM timetable_slots WHERE timetable_slots.id = attendance_records.slot_id), ''),
              start_time = COALESCE((SELECT start_time FROM timetable_slots WHERE timetable_slots.id = attendance_records.slot_id), ''),
              end_time = COALESCE((SELECT end_time FROM timetable_slots WHERE timetable_slots.id = attendance_records.slot_id), '')
            WHERE subject_code = '' AND subject_name = ''
          ''');
        }

        if (oldVersion < 3) {
          await db.execute('''
            CREATE TABLE IF NOT EXISTS lecture_overrides (
              slot_id INTEGER NOT NULL,
              date TEXT NOT NULL,
              subject_code TEXT NOT NULL DEFAULT '',
              subject_name TEXT NOT NULL,
              PRIMARY KEY (slot_id, date)
            )
          ''');
        }
      },
    );
  }

  Future<void> _safeExecute(Database db, String sql) async {
    try {
      await db.execute(sql);
    } catch (_) {
      // Ignore if column already exists on partial schema.
    }
  }

  // ---- Non-Destructive Timetable Management ----
  Future<int> addTimetableSlot(TimetableSlot slot) async {
    final db = await database;
    final data = slot.toMap();
    data.remove('id');
    return db.insert('timetable_slots', data);
  }

  Future<List<TimetableSlot>> getRegularSlotsForDay(String dayOfWeek) async {
    final db = await database;
    final rows = await db.query(
      'timetable_slots',
      where: 'day_of_week = ? AND is_extra = 0 AND is_active = 1',
      whereArgs: [dayOfWeek],
      orderBy: 'start_time ASC',
    );
    return rows.map((row) => TimetableSlot.fromMap(row)).toList();
  }

  Future<List<TimetableSlot>> getAllActiveRegularSlots() async {
    final db = await database;
    final rows = await db.query(
      'timetable_slots',
      where: 'is_extra = 0 AND is_active = 1',
      orderBy: 'day_of_week ASC, start_time ASC',
    );
    return rows.map((row) => TimetableSlot.fromMap(row)).toList();
  }

  Future<List<TimetableSlot>> getSlotsForDate({
    required String date,
    required String dayOfWeek,
  }) async {
    final db = await database;
    final rows = await db.query(
      'timetable_slots',
      where:
          'is_active = 1 AND ((is_extra = 0 AND day_of_week = ?) OR (is_extra = 1 AND extra_date = ?))',
      whereArgs: [dayOfWeek, date],
      orderBy: 'start_time ASC',
    );
    return rows.map((row) => TimetableSlot.fromMap(row)).toList();
  }

  Future<void> archiveTimetableSlot(int slotId) async {
    final db = await database;
    await db.update(
      'timetable_slots',
      {'is_active': 0},
      where: 'id = ?',
      whereArgs: [slotId],
    );
  }

  Future<void> replaceTimetableSlot({
    required int oldSlotId,
    required TimetableSlot newSlot,
  }) async {
    final db = await database;
    await db.transaction((txn) async {
      await txn.update(
        'timetable_slots',
        {'is_active': 0},
        where: 'id = ?',
        whereArgs: [oldSlotId],
      );
      final data = newSlot.toMap();
      data.remove('id');
      data['is_active'] = 1;
      await txn.insert('timetable_slots', data);
    });
  }

  Future<void> archiveEntireWeeklyTimetable() async {
    final db = await database;
    await db.update(
      'timetable_slots',
      {'is_active': 0},
      where: 'is_extra = 0 AND is_active = 1',
    );
  }

  Future<void> deleteExtraSlot({
    required int slotId,
    required String date,
  }) async {
    final db = await database;
    await db.transaction((txn) async {
      await txn.delete(
        'attendance_records',
        where: 'slot_id = ? AND date = ?',
        whereArgs: [slotId, date],
      );
      await txn.delete(
        'lecture_overrides',
        where: 'slot_id = ? AND date = ?',
        whereArgs: [slotId, date],
      );
      await txn.delete(
        'timetable_slots',
        where: 'id = ? AND is_extra = 1',
        whereArgs: [slotId],
      );
    });
    if (date.length >= 7) {
      await refreshMonthlyReport(date.substring(0, 7));
    }
  }

  // ---- One-Day Substitute Lecture Overrides (Timetable stays safe) ----
  Future<OverrideMap> getOverridesForDate(String date) async {
    final db = await database;
    final rows = await db.query(
      'lecture_overrides',
      where: 'date = ?',
      whereArgs: [date],
    );
    final OverrideMap result = {};
    for (final row in rows) {
      final item = LectureOverride.fromMap(row);
      result[item.slotId] = item;
    }
    return result;
  }

  Future<void> setLectureOverride({
    required int slotId,
    required String date,
    required String subjectName,
    String subjectCode = '',
  }) async {
    final db = await database;
    final cleanName = subjectName.trim();
    final cleanCode = subjectCode.trim().toUpperCase();

    await db.transaction((txn) async {
      await txn.insert(
        'lecture_overrides',
        {
          'slot_id': slotId,
          'date': date,
          'subject_code': cleanCode,
          'subject_name': cleanName,
        },
        conflictAlgorithm: ConflictAlgorithm.replace,
      );

      await txn.update(
        'attendance_records',
        {
          'subject_code': cleanCode,
          'subject_name': cleanName,
        },
        where: 'slot_id = ? AND date = ?',
        whereArgs: [slotId, date],
      );
    });

    if (date.length >= 7) {
      await refreshMonthlyReport(date.substring(0, 7));
    }
  }

  Future<void> clearLectureOverride({
    required int slotId,
    required String date,
  }) async {
    final db = await database;

    await db.transaction((txn) async {
      await txn.delete(
        'lecture_overrides',
        where: 'slot_id = ? AND date = ?',
        whereArgs: [slotId, date],
      );

      final slotRows = await txn.query(
        'timetable_slots',
        where: 'id = ?',
        whereArgs: [slotId],
        limit: 1,
      );
      if (slotRows.isNotEmpty) {
        final slot = slotRows.first;
        final originalCode = (slot['subject_code'] as String? ?? '').trim();
        final originalName = (slot['subject_name'] as String? ?? '').trim();
        await txn.update(
          'attendance_records',
          {
            'subject_code': originalCode,
            'subject_name': originalName,
          },
          where: 'slot_id = ? AND date = ?',
          whereArgs: [slotId, date],
        );
      }
    });

    if (date.length >= 7) {
      await refreshMonthlyReport(date.substring(0, 7));
    }
  }

  // ---- Unique Subject Names for Quick-Pick Chips ----
  Future<List<SubjectAttendanceStat>> getKnownSubjects() async {
    final db = await database;
    final Map<String, SubjectAttendanceStat> byName = {};

    void registerName(String rawName, String rawCode) {
      final name = rawName.trim();
      final code = rawCode.trim().toUpperCase();
      if (name.isEmpty) return;
      final key = name.toLowerCase();
      final existing = byName[key];
      if (existing == null) {
        byName[key] = SubjectAttendanceStat(
          subjectCode: code,
          subjectName: name,
          attended: 0,
          total: 0,
        );
      } else if (existing.subjectCode.isEmpty && code.isNotEmpty) {
        byName[key] = SubjectAttendanceStat(
          subjectCode: code,
          subjectName: existing.subjectName,
          attended: 0,
          total: 0,
        );
      }
    }

    final slotRows = await db.query(
      'timetable_slots',
      columns: ['subject_name', 'subject_code'],
    );
    for (final row in slotRows) {
      registerName(
        row['subject_name'] as String? ?? '',
        row['subject_code'] as String? ?? '',
      );
    }

    final overrideRows = await db.query(
      'lecture_overrides',
      columns: ['subject_name', 'subject_code'],
    );
    for (final row in overrideRows) {
      registerName(
        row['subject_name'] as String? ?? '',
        row['subject_code'] as String? ?? '',
      );
    }

    final attRows = await db.query(
      'attendance_records',
      columns: ['subject_name', 'subject_code'],
    );
    for (final row in attRows) {
      registerName(
        row['subject_name'] as String? ?? '',
        row['subject_code'] as String? ?? '',
      );
    }

    final result = byName.values.toList();
    result.sort(
      (a, b) => a.subjectName.toLowerCase().compareTo(
            b.subjectName.toLowerCase(),
          ),
    );
    return result;
  }

  Future<List<String>> getSubjectNamesForPicker() async {
    final db = await database;
    final seen = <String>{};
    final names = <String>[];

    void addName(String raw) {
      final clean = raw.trim();
      if (clean.isEmpty) return;
      final key = clean.toLowerCase();
      if (seen.contains(key)) return;
      seen.add(key);
      names.add(clean);
    }

    final known = await getKnownSubjects();
    for (final item in known) {
      addName(item.subjectName);
    }

    final sylRows = await db.query(
      'syllabus_items',
      columns: ['subject_name'],
    );
    for (final row in sylRows) {
      addName(row['subject_name'] as String? ?? '');
    }

    names.sort((a, b) => a.toLowerCase().compareTo(b.toLowerCase()));
    return names;
  }

  // ---- Anti-Spam Attendance Upsert (with Snapshot) ----
  Future<void> markAttendance({
    required int slotId,
    required String date,
    required String status,
    String? subjectCode,
    String? subjectName,
    String? startTime,
    String? endTime,
  }) async {
    final db = await database;
    var code = subjectCode ?? '';
    var name = subjectName ?? '';
    var start = startTime ?? '';
    var end = endTime ?? '';

    if (name.isEmpty) {
      final ovRows = await db.query(
        'lecture_overrides',
        where: 'slot_id = ? AND date = ?',
        whereArgs: [slotId, date],
        limit: 1,
      );
      if (ovRows.isNotEmpty) {
        final ov = ovRows.first;
        name = ov['subject_name'] as String? ?? '';
        code = ov['subject_code'] as String? ?? '';
      }
    }

    if (name.isEmpty || start.isEmpty || end.isEmpty) {
      final slotRows = await db.query(
        'timetable_slots',
        where: 'id = ?',
        whereArgs: [slotId],
        limit: 1,
      );
      if (slotRows.isNotEmpty) {
        final s = slotRows.first;
        if (name.isEmpty) {
          name = s['subject_name'] as String? ?? '';
          if (code.isEmpty) code = s['subject_code'] as String? ?? '';
        }
        if (start.isEmpty) start = s['start_time'] as String? ?? '';
        if (end.isEmpty) end = s['end_time'] as String? ?? '';
      }
    }

    await db.insert(
      'attendance_records',
      {
        'slot_id': slotId,
        'date': date,
        'status': status,
        'subject_code': code.trim().toUpperCase(),
        'subject_name': name.trim(),
        'start_time': start,
        'end_time': end,
      },
      conflictAlgorithm: ConflictAlgorithm.replace,
    );

    if (status == 'present') {
      final currentDayStatus = await getDayStatus(date);
      if (currentDayStatus == 'absent_day') {
        await db.delete(
          'day_statuses',
          where: 'date = ?',
          whereArgs: [date],
        );
      }
    }

    if (date.length >= 7) {
      await refreshMonthlyReport(date.substring(0, 7));
    }
  }

  Future<SlotStatusMap> getAttendanceMapForDate(String date) async {
    final db = await database;
    final rows = await db.query(
      'attendance_records',
      columns: ['slot_id', 'status'],
      where: 'date = ?',
      whereArgs: [date],
    );
    final SlotStatusMap result = {};
    for (final row in rows) {
      final id = row['slot_id'] as int?;
      final st = row['status'] as String?;
      if (id != null && st != null) {
        result[id] = st;
      }
    }
    return result;
  }

  Future<void> markAllSlotsAbsent({
    required String date,
    required String dayOfWeek,
    bool setWholeDayFlag = false,
  }) async {
    final db = await database;
    final slots = await getSlotsForDate(date: date, dayOfWeek: dayOfWeek);
    final overrides = await getOverridesForDate(date);

    await db.transaction((txn) async {
      if (setWholeDayFlag) {
        await txn.insert(
          'day_statuses',
          {'date': date, 'status': 'absent_day'},
          conflictAlgorithm: ConflictAlgorithm.replace,
        );
        await txn.delete('holidays', where: 'date = ?', whereArgs: [date]);
      }

      for (final slot in slots) {
        final slotId = slot.id;
        if (slotId == null) continue;
        final ov = overrides[slotId];
        final effectiveName = ov != null ? ov.subjectName : slot.subjectName;
        final effectiveCode = ov != null ? ov.subjectCode : slot.subjectCode;

        await txn.insert(
          'attendance_records',
          {
            'slot_id': slotId,
            'date': date,
            'status': 'absent',
            'subject_code': effectiveCode.trim().toUpperCase(),
            'subject_name': effectiveName.trim(),
            'start_time': slot.startTime,
            'end_time': slot.endTime,
          },
          conflictAlgorithm: ConflictAlgorithm.replace,
        );
      }
    });

    if (date.length >= 7) {
      await refreshMonthlyReport(date.substring(0, 7));
    }
  }

  // ---- Day Statuses: 'holiday', 'exam', 'absent_day' ----
  Future<String?> getDayStatus(String date) async {
    final db = await database;
    final rows = await db.query(
      'day_statuses',
      columns: ['status'],
      where: 'date = ?',
      whereArgs: [date],
      limit: 1,
    );
    if (rows.isNotEmpty) {
      return rows.first['status'] as String?;
    }
    return null;
  }

  Future<void> setDayStatus({
    required String date,
    required String dayOfWeek,
    required String? status,
    bool clearAttendance = false,
  }) async {
    final db = await database;

    if (status == null) {
      await db.transaction((txn) async {
        await txn.delete('day_statuses', where: 'date = ?', whereArgs: [date]);
        await txn.delete('holidays', where: 'date = ?', whereArgs: [date]);
        if (clearAttendance) {
          await txn.delete(
            'attendance_records',
            where: 'date = ?',
            whereArgs: [date],
          );
        }
      });
      if (date.length >= 7) {
        await refreshMonthlyReport(date.substring(0, 7));
      }
      return;
    }

    if (status == 'absent_day') {
      await markAllSlotsAbsent(
        date: date,
        dayOfWeek: dayOfWeek,
        setWholeDayFlag: true,
      );
      return;
    }

    await db.transaction((txn) async {
      await txn.insert(
        'day_statuses',
        {'date': date, 'status': status},
        conflictAlgorithm: ConflictAlgorithm.replace,
      );
      if (status == 'holiday') {
        await txn.insert(
          'holidays',
          {'date': date},
          conflictAlgorithm: ConflictAlgorithm.ignore,
        );
      } else {
        await txn.delete('holidays', where: 'date = ?', whereArgs: [date]);
      }
      await txn.delete(
        'attendance_records',
        where: 'date = ?',
        whereArgs: [date],
      );
    });

    if (date.length >= 7) {
      await refreshMonthlyReport(date.substring(0, 7));
    }
  }

  Future<void> setHoliday(String date, bool isHoliday) async {
    final parsed = DateTime.tryParse(date) ?? DateTime.now();
    const weekDays = [
      'Monday',
      'Tuesday',
      'Wednesday',
      'Thursday',
      'Friday',
      'Saturday',
      'Sunday',
    ];
    await setDayStatus(
      date: date,
      dayOfWeek: weekDays[parsed.weekday - 1],
      status: isHoliday ? 'holiday' : null,
    );
  }

  Future<bool> isHoliday(String date) async {
    final status = await getDayStatus(date);
    return status == 'holiday';
  }

  // ---- Attendance Math (Overall, Monthly & Per-Subject by Subject Name) ----
  Future<AttendanceSummary> getOverallAttendance() async {
    final db = await database;
    final rows = await db.query('attendance_records', columns: ['status']);
    int attended = 0;
    for (final row in rows) {
      if (row['status'] == 'present') {
        attended++;
      }
    }
    return AttendanceSummary(attended: attended, total: rows.length);
  }

  Future<AttendanceSummary> getMonthlyAttendance(String yearMonth) async {
    final db = await database;
    final rows = await db.query(
      'attendance_records',
      columns: ['status'],
      where: 'date LIKE ?',
      whereArgs: ['$yearMonth%'],
    );
    int attended = 0;
    for (final row in rows) {
      if (row['status'] == 'present') {
        attended++;
      }
    }
    return AttendanceSummary(attended: attended, total: rows.length);
  }

  Future<List<SubjectAttendanceStat>> getSubjectStats({
    String? yearMonth,
  }) async {
    final db = await database;
    final rows = yearMonth == null
        ? await db.query('attendance_records')
        : await db.query(
            'attendance_records',
            where: 'date LIKE ?',
            whereArgs: ['$yearMonth%'],
          );

    final Map<String, String> displayNames = {};
    final Map<String, String> codes = {};
    final Map<String, int> attendedMap = {};
    final Map<String, int> totalMap = {};

    for (final row in rows) {
      final rawName = (row['subject_name'] as String? ?? '').trim();
      final rawCode = (row['subject_code'] as String? ?? '').trim().toUpperCase();
      final displayName = rawName.isNotEmpty
          ? rawName
          : (rawCode.isNotEmpty ? rawCode : 'General');
      final key = displayName.toLowerCase();

      displayNames[key] ??= displayName;
      if ((codes[key] ?? '').isEmpty && rawCode.isNotEmpty) {
        codes[key] = rawCode;
      }
      totalMap[key] = (totalMap[key] ?? 0) + 1;
      if (row['status'] == 'present') {
        attendedMap[key] = (attendedMap[key] ?? 0) + 1;
      }
    }

    final List<SubjectAttendanceStat> list = [];
    for (final entry in totalMap.entries) {
      final key = entry.key;
      list.add(
        SubjectAttendanceStat(
          subjectCode: codes[key] ?? '',
          subjectName: displayNames[key] ?? key,
          attended: attendedMap[key] ?? 0,
          total: entry.value,
        ),
      );
    }
    list.sort(
      (a, b) => a.subjectName.toLowerCase().compareTo(
            b.subjectName.toLowerCase(),
          ),
    );
    return list;
  }

  // ---- Lightweight Stored Monthly Reports ----
  Future<MonthlyReport> refreshMonthlyReport(String yearMonth) async {
    final db = await database;
    final summary = await getMonthlyAttendance(yearMonth);
    final subjects = await getSubjectStats(yearMonth: yearMonth);

    final dayRows = await db.query(
      'day_statuses',
      columns: ['status'],
      where: 'date LIKE ?',
      whereArgs: ['$yearMonth%'],
    );

    int holidayDays = 0;
    int examDays = 0;
    int absentDays = 0;
    for (final row in dayRows) {
      final st = row['status'] as String?;
      if (st == 'holiday') holidayDays++;
      if (st == 'exam') examDays++;
      if (st == 'absent_day') absentDays++;
    }

    final report = MonthlyReport(
      yearMonth: yearMonth,
      attended: summary.attended,
      total: summary.total,
      holidayDays: holidayDays,
      examDays: examDays,
      absentDays: absentDays,
      subjects: subjects,
      updatedAt: DateTime.now().toIso8601String(),
    );

    final currentMonth = DateFormat('yyyy-MM').format(DateTime.now());
    final isEmptyPastMonth = yearMonth != currentMonth &&
        summary.total == 0 &&
        holidayDays == 0 &&
        examDays == 0 &&
        absentDays == 0;

    if (isEmptyPastMonth) {
      await db.delete(
        'monthly_reports',
        where: 'year_month = ?',
        whereArgs: [yearMonth],
      );
    } else {
      await db.insert(
        'monthly_reports',
        report.toMap(),
        conflictAlgorithm: ConflictAlgorithm.replace,
      );
    }

    return report;
  }

  Future<List<MonthlyReport>> getAllMonthlyReports() async {
    final db = await database;
    final currentMonth = DateFormat('yyyy-MM').format(DateTime.now());

    await refreshMonthlyReport(currentMonth);

    final months = <String>{currentMonth};
    final attMonths = await db.rawQuery(
      'SELECT DISTINCT substr(date, 1, 7) AS ym FROM attendance_records',
    );
    for (final row in attMonths) {
      final ym = row['ym'] as String?;
      if (ym != null && ym.length == 7) months.add(ym);
    }
    final statusMonths = await db.rawQuery(
      'SELECT DISTINCT substr(date, 1, 7) AS ym FROM day_statuses',
    );
    for (final row in statusMonths) {
      final ym = row['ym'] as String?;
      if (ym != null && ym.length == 7) months.add(ym);
    }

    final storedRows = await db.query(
      'monthly_reports',
      columns: ['year_month'],
    );
    final storedSet = <String>{};
    for (final row in storedRows) {
      final ym = row['year_month'] as String?;
      if (ym != null) storedSet.add(ym);
    }

    for (final ym in months) {
      if (!storedSet.contains(ym)) {
        await refreshMonthlyReport(ym);
      }
    }

    final allRows = await db.query(
      'monthly_reports',
      orderBy: 'year_month DESC',
    );
    return allRows.map((row) => MonthlyReport.fromMap(row)).toList();
  }

  // ---- Syllabus CRUD (Fully Editable + Anti-Duplicate Code Import) ----
  Future<List<SyllabusItem>> getSyllabusItemsForSemester(int semester) async {
    final db = await database;
    final rows = await db.query(
      'syllabus_items',
      where: 'semester = ?',
      whereArgs: [semester],
      orderBy: 'id ASC',
    );
    return rows.map((row) => SyllabusItem.fromMap(row)).toList();
  }

  Future<int> insertSyllabusItem(SyllabusItem item) async {
    final db = await database;
    final data = item.toMap();
    data.remove('id');
    return db.insert('syllabus_items', data);
  }

  Future<int> insertSyllabusBatch(List<SyllabusItem> items) async {
    if (items.isEmpty) return 0;
    final db = await database;
    int added = 0;

    await db.transaction((txn) async {
      final existingRows = await txn.query(
        'syllabus_items',
        columns: ['semester', 'subject_name', 'module_name', 'topic_title'],
      );
      final existingKeys = <String>{};
      for (final row in existingRows) {
        final key =
            '${row['semester']}|${(row['subject_name'] as String? ?? '').trim().toLowerCase()}|${(row['module_name'] as String? ?? '').trim().toLowerCase()}|${(row['topic_title'] as String? ?? '').trim().toLowerCase()}';
        existingKeys.add(key);
      }

      for (final item in items) {
        final key =
            '${item.semester}|${item.subjectName.trim().toLowerCase()}|${item.moduleName.trim().toLowerCase()}|${item.topicTitle.trim().toLowerCase()}';
        if (existingKeys.contains(key)) continue;
        final data = item.toMap();
        data.remove('id');
        await txn.insert('syllabus_items', data);
        existingKeys.add(key);
        added++;
      }
    });

    return added;
  }

  Future<void> updateSyllabusItem(SyllabusItem item) async {
    final itemId = item.id;
    if (itemId == null) return;
    final db = await database;
    final data = item.toMap();
    data.remove('id');
    await db.update(
      'syllabus_items',
      data,
      where: 'id = ?',
      whereArgs: [itemId],
    );
  }

  Future<void> toggleSyllabusCompleted(int id, bool isCompleted) async {
    final db = await database;
    await db.update(
      'syllabus_items',
      {'is_completed': isCompleted ? 1 : 0},
      where: 'id = ?',
      whereArgs: [id],
    );
  }

  Future<void> toggleSyllabusPyq(int id, bool isPyq) async {
    final db = await database;
    await db.update(
      'syllabus_items',
      {'is_pyq': isPyq ? 1 : 0},
      where: 'id = ?',
      whereArgs: [id],
    );
  }

  Future<void> deleteSyllabusItem(int id) async {
    final db = await database;
    await db.delete(
      'syllabus_items',
      where: 'id = ?',
      whereArgs: [id],
    );
  }

  Future<void> renameSyllabusSubject({
    required int semester,
    required String oldName,
    required String newName,
    required String newCode,
  }) async {
    final db = await database;
    await db.update(
      'syllabus_items',
      {
        'subject_name': newName.trim(),
        'subject_code': newCode.trim().toUpperCase(),
      },
      where: 'semester = ? AND LOWER(subject_name) = ?',
      whereArgs: [semester, oldName.trim().toLowerCase()],
    );
  }

  Future<void> deleteSyllabusSubject({
    required int semester,
    required String subjectName,
  }) async {
    final db = await database;
    await db.delete(
      'syllabus_items',
      where: 'semester = ? AND LOWER(subject_name) = ?',
      whereArgs: [semester, subjectName.trim().toLowerCase()],
    );
  }

  Future<void> renameSyllabusModule({
    required int semester,
    required String subjectName,
    required String oldModuleName,
    required String newModuleName,
  }) async {
    final db = await database;
    await db.update(
      'syllabus_items',
      {'module_name': newModuleName.trim()},
      where:
          'semester = ? AND LOWER(subject_name) = ? AND LOWER(module_name) = ?',
      whereArgs: [
        semester,
        subjectName.trim().toLowerCase(),
        oldModuleName.trim().toLowerCase(),
      ],
    );
  }

  Future<void> deleteSyllabusModule({
    required int semester,
    required String subjectName,
    required String moduleName,
  }) async {
    final db = await database;
    await db.delete(
      'syllabus_items',
      where:
          'semester = ? AND LOWER(subject_name) = ? AND LOWER(module_name) = ?',
      whereArgs: [
        semester,
        subjectName.trim().toLowerCase(),
        moduleName.trim().toLowerCase(),
      ],
    );
  }

  // ---- Tasks & Assignments CRUD ----
  Future<List<TaskItem>> getAllTasks() async {
    final db = await database;
    final rows = await db.rawQuery('''
      SELECT * FROM tasks
      ORDER BY
        CASE WHEN status = 'process' THEN 0 ELSE 1 END,
        date ASC,
        COALESCE(start_time, '99:99') ASC,
        id DESC
    ''');
    return rows.map((row) => TaskItem.fromMap(row)).toList();
  }

  Future<int> insertTask(TaskItem task) async {
    final db = await database;
    final data = task.toMap();
    data.remove('id');
    return db.insert('tasks', data);
  }

  Future<void> updateTask(TaskItem task) async {
    final taskId = task.id;
    if (taskId == null) return;
    final db = await database;
    final data = task.toMap();
    data.remove('id');
    await db.update(
      'tasks',
      data,
      where: 'id = ?',
      whereArgs: [taskId],
    );
  }

  Future<void> toggleTaskStatus(int id, String newStatus) async {
    final db = await database;
    await db.update(
      'tasks',
      {'status': newStatus},
      where: 'id = ?',
      whereArgs: [id],
    );
  }

  Future<void> deleteTask(int id) async {
    final db = await database;
    await db.delete(
      'tasks',
      where: 'id = ?',
      whereArgs: [id],
    );
  }

  // ---- Focus Hours CRUD & Stats ----
  Future<int> insertFocusSession(FocusSession session) async {
    final db = await database;
    final data = session.toMap();
    data.remove('id');
    return db.insert('focus_sessions', data);
  }

  Future<List<FocusSession>> getFocusSessionsForDate(String date) async {
    final db = await database;
    final rows = await db.query(
      'focus_sessions',
      where: 'date = ?',
      whereArgs: [date],
      orderBy: 'id DESC',
    );
    return rows.map((row) => FocusSession.fromMap(row)).toList();
  }

  Future<void> deleteFocusSession(int id) async {
    final db = await database;
    await db.delete(
      'focus_sessions',
      where: 'id = ?',
      whereArgs: [id],
    );
  }

  Future<int> getFocusSecondsForDate(String date) async {
    final db = await database;
    final rows = await db.query(
      'focus_sessions',
      columns: ['duration_seconds'],
      where: 'date = ?',
      whereArgs: [date],
    );
    int total = 0;
    for (final row in rows) {
      total += (row['duration_seconds'] as int? ?? 0);
    }
    return total;
  }

  Future<int> getFocusSecondsBetween(String startDate, String endDate) async {
    final db = await database;
    final rows = await db.query(
      'focus_sessions',
      columns: ['duration_seconds'],
      where: 'date >= ? AND date <= ?',
      whereArgs: [startDate, endDate],
    );
    int total = 0;
    for (final row in rows) {
      total += (row['duration_seconds'] as int? ?? 0);
    }
    return total;
  }

  Future<int> getTotalFocusSeconds() async {
    final db = await database;
    final rows = await db.query(
      'focus_sessions',
      columns: ['duration_seconds'],
    );
    int total = 0;
    for (final row in rows) {
      total += (row['duration_seconds'] as int? ?? 0);
    }
    return total;
  }

  Future<List<DailyFocusTotal>> getDailyFocusTotals(int days) async {
    final now = DateTime.now();
    final start = DateTime(now.year, now.month, now.day - (days - 1));
    final startIso = DateFormat('yyyy-MM-dd').format(start);
    final endIso = DateFormat('yyyy-MM-dd').format(now);

    final db = await database;
    final rows = await db.query(
      'focus_sessions',
      columns: ['date', 'duration_seconds'],
      where: 'date >= ? AND date <= ?',
      whereArgs: [startIso, endIso],
    );

    final totalsByDate = <String, int>{};
    for (final row in rows) {
      final date = row['date'] as String? ?? '';
      final sec = row['duration_seconds'] as int? ?? 0;
      if (date.isNotEmpty) {
        totalsByDate[date] = (totalsByDate[date] ?? 0) + sec;
      }
    }

    const letters = ['M', 'T', 'W', 'T', 'F', 'S', 'S'];
    final list = <DailyFocusTotal>[];
    for (int i = 0; i < days; i++) {
      final d = DateTime(start.year, start.month, start.day + i);
      final iso = DateFormat('yyyy-MM-dd').format(d);
      list.add(
        DailyFocusTotal(
          date: iso,
          shortLabel: letters[d.weekday - 1],
          seconds: totalsByDate[iso] ?? 0,
        ),
      );
    }
    return list;
  }

  // ---- Milestone 6: Stats, Full Backup/Restore, Timetable & Exam Import ----
  Future<int> _countQuery(Database db, String sql) async {
    final rows = await db.rawQuery(sql);
    return Sqflite.firstIntValue(rows) ?? 0;
  }

  Future<DatabaseStats> getDatabaseStats() async {
    final db = await database;
    final activeLectures = await _countQuery(
      db,
      'SELECT COUNT(*) FROM timetable_slots WHERE is_extra = 0 AND is_active = 1',
    );
    final attendanceRecords = await _countQuery(
      db,
      'SELECT COUNT(*) FROM attendance_records',
    );
    final monthlyReports = await _countQuery(
      db,
      'SELECT COUNT(*) FROM monthly_reports',
    );
    final syllabusTopics = await _countQuery(
      db,
      'SELECT COUNT(*) FROM syllabus_items',
    );
    final tasks = await _countQuery(db, 'SELECT COUNT(*) FROM tasks');
    final focusSessions = await _countQuery(
      db,
      'SELECT COUNT(*) FROM focus_sessions',
    );

    return DatabaseStats(
      activeLectures: activeLectures,
      attendanceRecords: attendanceRecords,
      monthlyReports: monthlyReports,
      syllabusTopics: syllabusTopics,
      tasks: tasks,
      focusSessions: focusSessions,
    );
  }

  Future<JsonMap> exportFullDatabaseMap() async {
    final db = await database;
    final tables = <String, dynamic>{};
    for (final tableName in _tableColumns.keys) {
      final rows = await db.query(tableName);
      tables[tableName] = rows;
    }
    return tables;
  }

  Future<void> restoreFullDatabaseMap(JsonMap rawTables) async {
    final sanitized = <String, DbRowList>{};

    for (final entry in _tableColumns.entries) {
      final tableName = entry.key;
      final allowedCols = entry.value.toSet();
      final rawList = rawTables[tableName];
      final cleanRows = <DbRow>[];

      if (rawList != null) {
        if (rawList is! List) {
          throw FormatException('Table "$tableName" is not a valid list.');
        }
        for (final item in rawList) {
          if (item is! Map) continue;
          final row = <String, Object?>{};
          item.forEach((key, value) {
            final col = key.toString();
            if (allowedCols.contains(col)) {
              row[col] = value;
            }
          });
          if (row.isNotEmpty) {
            cleanRows.add(row);
          }
        }
      }
      sanitized[tableName] = cleanRows;
    }

    final db = await database;
    await db.transaction((txn) async {
      for (final tableName in _tableColumns.keys) {
        await txn.delete(tableName);
      }
      for (final entry in sanitized.entries) {
        final tableName = entry.key;
        for (final row in entry.value) {
          await txn.insert(
            tableName,
            row,
            conflictAlgorithm: ConflictAlgorithm.replace,
          );
        }
      }
    });
  }

  Future<int> importWeeklyTimetable({
    required List<TimetableSlot> slots,
    required bool replaceExisting,
  }) async {
    if (slots.isEmpty) return 0;
    final db = await database;
    int added = 0;

    await db.transaction((txn) async {
      final existingKeys = <String>{};
      if (replaceExisting) {
        await txn.update(
          'timetable_slots',
          {'is_active': 0},
          where: 'is_extra = 0 AND is_active = 1',
        );
      } else {
        final currentRows = await txn.query(
          'timetable_slots',
          columns: ['day_of_week', 'subject_name', 'start_time', 'end_time'],
          where: 'is_extra = 0 AND is_active = 1',
        );
        for (final row in currentRows) {
          final key =
              '${(row['day_of_week'] as String? ?? '').toLowerCase()}|${(row['subject_name'] as String? ?? '').trim().toLowerCase()}|${row['start_time']}|${row['end_time']}';
          existingKeys.add(key);
        }
      }

      for (final slot in slots) {
        final key =
            '${slot.dayOfWeek.toLowerCase()}|${slot.subjectName.trim().toLowerCase()}|${slot.startTime}|${slot.endTime}';
        if (!replaceExisting && existingKeys.contains(key)) continue;

        await txn.insert('timetable_slots', {
          'day_of_week': slot.dayOfWeek,
          'subject_code': '',
          'subject_name': slot.subjectName.trim(),
          'start_time': slot.startTime,
          'end_time': slot.endTime,
          'is_extra': 0,
          'extra_date': null,
          'is_active': 1,
        });
        existingKeys.add(key);
        added++;
      }
    });

    return added;
  }

  Future<int> countAttendanceOnDates(List<String> dates) async {
    if (dates.isEmpty) return 0;
    final db = await database;
    final uniqueDates = dates.toSet().toList();
    final placeholders = List.filled(uniqueDates.length, '?').join(',');
    final rows = await db.rawQuery(
      'SELECT COUNT(*) FROM attendance_records WHERE date IN ($placeholders)',
      uniqueDates,
    );
    return Sqflite.firstIntValue(rows) ?? 0;
  }

  Future<ExamImportOutcome> importExamTimetable({
    required List<ExamSeedRow> exams,
  }) async {
    if (exams.isEmpty) {
      return const ExamImportOutcome(examDaysMarked: 0, createdTasks: []);
    }

    final db = await database;
    final touchedMonths = <String>{};
    final markedDates = <String>{};
    final createdTasks = <TaskItem>[];

    await db.transaction((txn) async {
      final existingTaskRows = await txn.query(
        'tasks',
        columns: ['title', 'date'],
      );
      final existingTaskKeys = <String>{};
      for (final row in existingTaskRows) {
        final key =
            '${(row['title'] as String? ?? '').trim().toLowerCase()}|${row['date']}';
        existingTaskKeys.add(key);
      }

      for (final exam in exams) {
        final date = exam.date;
        if (!markedDates.contains(date)) {
          await txn.insert(
            'day_statuses',
            {'date': date, 'status': 'exam'},
            conflictAlgorithm: ConflictAlgorithm.replace,
          );
          await txn.delete('holidays', where: 'date = ?', whereArgs: [date]);
          await txn.delete(
            'attendance_records',
            where: 'date = ?',
            whereArgs: [date],
          );
          markedDates.add(date);
          if (date.length >= 7) {
            touchedMonths.add(date.substring(0, 7));
          }
        }

        final examLabel = exam.examName.trim();
        final title = examLabel.isEmpty
            ? '${exam.subjectName.trim()} Exam'
            : '$examLabel: ${exam.subjectName.trim()}';
        final key = '${title.toLowerCase()}|$date';
        if (existingTaskKeys.contains(key)) continue;

        final id = await txn.insert('tasks', {
          'title': title,
          'type': 'task',
          'subject_code': exam.subjectName.trim(),
          'date': date,
          'start_time': exam.startTime,
          'end_time': exam.endTime,
          'status': 'process',
        });
        existingTaskKeys.add(key);

        createdTasks.add(
          TaskItem(
            id: id,
            title: title,
            type: 'task',
            subjectCode: exam.subjectName.trim(),
            date: date,
            startTime: exam.startTime,
            endTime: exam.endTime,
            status: 'process',
          ),
        );
      }
    });

    for (final ym in touchedMonths) {
      await refreshMonthlyReport(ym);
    }

    return ExamImportOutcome(
      examDaysMarked: markedDates.length,
      createdTasks: createdTasks,
    );
  }

  Future<void> clearAllData() async {
    final db = await database;
    await db.transaction((txn) async {
      for (final tableName in _tableColumns.keys) {
        await txn.delete(tableName);
      }
    });
  }
}
