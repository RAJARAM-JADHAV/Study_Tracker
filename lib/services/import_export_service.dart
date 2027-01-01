import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';

import '../db/database_helper.dart';
import '../models/study_models.dart';
import 'notification_service.dart';

enum ImportKind { weeklyTimetable, examTimetable, fullBackup }

class ParsedBackupData {
  final Map<String, dynamic> profile;
  final Map<String, dynamic> tables;
  final int lectureCount;
  final int attendanceCount;
  final int reportCount;
  final int syllabusCount;
  final int taskCount;
  final int focusCount;
  final String exportedAt;

  const ParsedBackupData({
    required this.profile,
    required this.tables,
    required this.lectureCount,
    required this.attendanceCount,
    required this.reportCount,
    required this.syllabusCount,
    required this.taskCount,
    required this.focusCount,
    required this.exportedAt,
  });
}

class ParsedImportResult {
  final ImportKind? kind;
  final List<TimetableSlot> weeklySlots;
  final List<ExamSeedRow> examRows;
  final ParsedBackupData? backupData;
  final String? errorMessage;

  const ParsedImportResult({
    this.kind,
    this.weeklySlots = const [],
    this.examRows = const [],
    this.backupData,
    this.errorMessage,
  });

  bool get isValid => errorMessage == null && kind != null;
}

class RestoredProfileValues {
  final String userName;
  final String greetingPrefix;
  final int semester;
  final bool isDarkMode;
  final bool profileSetupDone;

  const RestoredProfileValues({
    required this.userName,
    required this.greetingPrefix,
    required this.semester,
    required this.isDarkMode,
    required this.profileSetupDone,
  });
}

class ImportExportService {
  static const List<String> _weekDays = [
    'Monday',
    'Tuesday',
    'Wednesday',
    'Thursday',
    'Friday',
    'Saturday',
    'Sunday',
  ];

  static const String universalGeminiPrompt = '''
Read the attached college timetable image and return ONLY valid JSON (no extra text).
My details: Branch/Division = [e.g., Div A], Practical Batch = [e.g., A1]

First decide which type of image this is:
1) If it lists weekdays (Mon-Sun) for regular classes, use "type": "weekly_timetable".
   - Expand short names (like AM-I, BEEE, CP) using the legend/table if present.
   - Skip tea break and lunch break.
   - Keep only my Division and Batch for practical slots.
   - Combine back-to-back merged lab periods into one start_time and end_time.
   - Use 24-hour time ("HH:mm"). Do NOT include subject codes.
   Format:
   {
     "type": "weekly_timetable",
     "lectures": [
       {"day": "Monday", "subject_name": "Applied Mathematics I", "start_time": "09:00", "end_time": "10:00"}
     ]
   }

2) If it lists specific calendar dates for tests/exams, use "type": "exam_timetable".
   - Keep only my Branch/Department column.
   - If a cell mentions its own time, use that time instead of the row time.
   - Use "YYYY-MM-DD" for date and 24-hour "HH:mm" for times.
   Format:
   {
     "type": "exam_timetable",
     "exams": [
       {"exam_name": "MSE-I", "date": "2027-01-25", "subject_name": "Database Management Systems", "start_time": "10:15", "end_time": "11:00"}
     ]
   }
''';

  static String _stripCodeFences(String raw) {
    var text = raw.trim();
    if (text.startsWith('```')) {
      final firstNewline = text.indexOf('\n');
      if (firstNewline != -1) {
        text = text.substring(firstNewline + 1);
      } else {
        text = text.replaceFirst('```', '');
      }
    }
    if (text.endsWith('```')) {
      text = text.substring(0, text.length - 3);
    }
    return text.trim();
  }

  static String? _normalizeDay(String raw) {
    final clean = raw.trim().toLowerCase();
    if (clean.startsWith('mon')) return 'Monday';
    if (clean.startsWith('tue')) return 'Tuesday';
    if (clean.startsWith('wed')) return 'Wednesday';
    if (clean.startsWith('thu')) return 'Thursday';
    if (clean.startsWith('fri')) return 'Friday';
    if (clean.startsWith('sat')) return 'Saturday';
    if (clean.startsWith('sun')) return 'Sunday';
    return null;
  }

  static String? _normalizeDate(String raw) {
    final clean = raw.trim();
    final isoMatch =
        RegExp(r'^(\d{4})[-/](\d{1,2})[-/](\d{1,2})$').firstMatch(clean);
    if (isoMatch != null) {
      final y = int.tryParse(isoMatch.group(1) ?? '');
      final m = int.tryParse(isoMatch.group(2) ?? '');
      final d = int.tryParse(isoMatch.group(3) ?? '');
      if (y != null && m != null && d != null) {
        final dt = DateTime(y, m, d);
        if (dt.year == y && dt.month == m && dt.day == d) {
          return '${y.toString().padLeft(4, '0')}-${m.toString().padLeft(2, '0')}-${d.toString().padLeft(2, '0')}';
        }
      }
      return null;
    }

    final dmyMatch =
        RegExp(r'^(\d{1,2})[-/](\d{1,2})[-/](\d{4})$').firstMatch(clean);
    if (dmyMatch != null) {
      final d = int.tryParse(dmyMatch.group(1) ?? '');
      final m = int.tryParse(dmyMatch.group(2) ?? '');
      final y = int.tryParse(dmyMatch.group(3) ?? '');
      if (y != null && m != null && d != null) {
        final dt = DateTime(y, m, d);
        if (dt.year == y && dt.month == m && dt.day == d) {
          return '${y.toString().padLeft(4, '0')}-${m.toString().padLeft(2, '0')}-${d.toString().padLeft(2, '0')}';
        }
      }
    }
    return null;
  }

  static String? _normalizeTime(String raw) {
    final clean = raw.trim().toLowerCase();
    final hmMatch =
        RegExp(r'^(\d{1,2})[:.](\d{2})\s*(am|pm)?$').firstMatch(clean);
    if (hmMatch != null) {
      var h = int.tryParse(hmMatch.group(1) ?? '');
      final m = int.tryParse(hmMatch.group(2) ?? '');
      final suffix = hmMatch.group(3);
      if (h == null || m == null || m < 0 || m > 59) return null;
      if (suffix == 'pm' && h < 12) h += 12;
      if (suffix == 'am' && h == 12) h = 0;
      if (h < 0 || h > 23) return null;
      return '${h.toString().padLeft(2, '0')}:${m.toString().padLeft(2, '0')}';
    }

    final hOnlyMatch = RegExp(r'^(\d{1,2})\s*(am|pm)$').firstMatch(clean);
    if (hOnlyMatch != null) {
      var h = int.tryParse(hOnlyMatch.group(1) ?? '');
      final suffix = hOnlyMatch.group(2);
      if (h == null) return null;
      if (suffix == 'pm' && h < 12) h += 12;
      if (suffix == 'am' && h == 12) h = 0;
      if (h < 0 || h > 23) return null;
      return '${h.toString().padLeft(2, '0')}:00';
    }
    return null;
  }

  static int _toMinutes(String hhmm) {
    final parts = hhmm.split(':');
    if (parts.length != 2) return 0;
    final h = int.tryParse(parts[0]) ?? 0;
    final m = int.tryParse(parts[1]) ?? 0;
    return h * 60 + m;
  }

  static String _addMinutes(String hhmm, int deltaMinutes) {
    var total = _toMinutes(hhmm) + deltaMinutes;
    if (total > 23 * 60 + 59) total = 23 * 60 + 59;
    if (total < 0) total = 0;
    final h = total ~/ 60;
    final m = total % 60;
    return '${h.toString().padLeft(2, '0')}:${m.toString().padLeft(2, '0')}';
  }

  static int _listLength(dynamic raw) {
    return raw is List ? raw.length : 0;
  }

  static ParsedImportResult parseJsonInput(String rawInput) {
    final cleaned = _stripCodeFences(rawInput);
    if (cleaned.isEmpty) {
      return const ParsedImportResult(
        errorMessage: 'Paste a JSON file first.',
      );
    }

    dynamic decoded;
    try {
      decoded = jsonDecode(cleaned);
    } catch (_) {
      return const ParsedImportResult(
        errorMessage:
            'Invalid JSON format. Copy only the JSON output from Gemini or a saved backup.',
      );
    }

    // Handle root JSON object
    if (decoded is Map) {
      final type = (decoded['type'] ?? '').toString().trim().toLowerCase();

      if (type == 'study_tracker_backup' || decoded.containsKey('tables')) {
        return _parseBackupObject(decoded);
      }
      if (type == 'weekly_timetable' || decoded.containsKey('lectures')) {
        final rawList = decoded['lectures'];
        if (rawList is! List) {
          return const ParsedImportResult(
            errorMessage: 'Weekly timetable JSON is missing the "lectures" list.',
          );
        }
        return _parseWeeklyList(rawList);
      }
      if (type == 'exam_timetable' || decoded.containsKey('exams')) {
        final rawList = decoded['exams'];
        if (rawList is! List) {
          return const ParsedImportResult(
            errorMessage: 'Exam timetable JSON is missing the "exams" list.',
          );
        }
        return _parseExamList(rawList);
      }

      return const ParsedImportResult(
        errorMessage:
            'Could not detect JSON type. Use the universal Gemini prompt or a Study Tracker backup file.',
      );
    }

    // Handle bare JSON array fallback
    if (decoded is List && decoded.isNotEmpty && decoded.first is Map) {
      final first = decoded.first as Map;
      if (first.containsKey('date')) {
        return _parseExamList(decoded);
      }
      if (first.containsKey('day') || first.containsKey('day_of_week')) {
        return _parseWeeklyList(decoded);
      }
    }

    return const ParsedImportResult(
      errorMessage:
          'Unrecognized JSON structure. Paste a weekly timetable, exam timetable, or full backup.',
    );
  }

  static ParsedImportResult _parseWeeklyList(List<dynamic> rawList) {
    final slots = <TimetableSlot>[];
    for (final entry in rawList) {
      if (entry is! Map) continue;
      final dayRaw = (entry['day'] ?? entry['day_of_week'] ?? '').toString();
      final day = _normalizeDay(dayRaw);
      final name =
          (entry['subject_name'] ?? entry['subject'] ?? entry['name'] ?? '')
              .toString()
              .trim();
      final startRaw =
          (entry['start_time'] ?? entry['start'] ?? '').toString();
      final endRaw = (entry['end_time'] ?? entry['end'] ?? '').toString();

      final start = _normalizeTime(startRaw);
      if (day == null || name.isEmpty || start == null) continue;

      var end = _normalizeTime(endRaw);
      if (end == null || _toMinutes(end) <= _toMinutes(start)) {
        end = _addMinutes(start, 60);
      }

      slots.add(
        TimetableSlot(
          dayOfWeek: day,
          subjectCode: '',
          subjectName: name,
          startTime: start,
          endTime: end,
          isExtra: false,
          isActive: true,
        ),
      );
    }

    if (slots.isEmpty) {
      return const ParsedImportResult(
        errorMessage:
            'No valid lectures found. Check that each item has day, subject_name, and start_time.',
      );
    }

    slots.sort((a, b) {
      final dayA = _weekDays.indexOf(a.dayOfWeek);
      final dayB = _weekDays.indexOf(b.dayOfWeek);
      if (dayA != dayB) return dayA.compareTo(dayB);
      return a.startTime.compareTo(b.startTime);
    });

    return ParsedImportResult(
      kind: ImportKind.weeklyTimetable,
      weeklySlots: slots,
    );
  }

  static ParsedImportResult _parseExamList(List<dynamic> rawList) {
    final exams = <ExamSeedRow>[];
    for (final entry in rawList) {
      if (entry is! Map) continue;
      final examName =
          (entry['exam_name'] ?? entry['exam'] ?? '').toString().trim();
      final dateRaw = (entry['date'] ?? '').toString();
      final date = _normalizeDate(dateRaw);
      final name =
          (entry['subject_name'] ?? entry['subject'] ?? entry['name'] ?? '')
              .toString()
              .trim();
      final startRaw =
          (entry['start_time'] ?? entry['start'] ?? '').toString();
      final endRaw = (entry['end_time'] ?? entry['end'] ?? '').toString();

      if (date == null || name.isEmpty) continue;
      final start = _normalizeTime(startRaw) ?? '09:00';
      var end = _normalizeTime(endRaw);
      if (end == null || _toMinutes(end) <= _toMinutes(start)) {
        end = _addMinutes(start, 60);
      }

      exams.add(
        ExamSeedRow(
          examName: examName,
          date: date,
          subjectName: name,
          startTime: start,
          endTime: end,
        ),
      );
    }

    if (exams.isEmpty) {
      return const ParsedImportResult(
        errorMessage:
            'No valid exam entries found. Check that each item has date and subject_name.',
      );
    }

    exams.sort((a, b) {
      final d = a.date.compareTo(b.date);
      if (d != 0) return d;
      return a.startTime.compareTo(b.startTime);
    });

    return ParsedImportResult(
      kind: ImportKind.examTimetable,
      examRows: exams,
    );
  }

  static ParsedImportResult _parseBackupObject(Map<dynamic, dynamic> rawMap) {
    final rawTables = rawMap['tables'];
    if (rawTables is! Map) {
      return const ParsedImportResult(
        errorMessage: 'Backup JSON is missing the "tables" data.',
      );
    }

    final cleanTables = <String, dynamic>{};
    rawTables.forEach((key, value) {
      cleanTables[key.toString()] = value;
    });

    final cleanProfile = <String, dynamic>{};
    final rawProfile = rawMap['profile'];
    if (rawProfile is Map) {
      rawProfile.forEach((key, value) {
        cleanProfile[key.toString()] = value;
      });
    }

    final exportedAt = (rawMap['exported_at'] ?? '').toString();

    return ParsedImportResult(
      kind: ImportKind.fullBackup,
      backupData: ParsedBackupData(
        profile: cleanProfile,
        tables: cleanTables,
        lectureCount: _listLength(cleanTables['timetable_slots']),
        attendanceCount: _listLength(cleanTables['attendance_records']),
        reportCount: _listLength(cleanTables['monthly_reports']),
        syllabusCount: _listLength(cleanTables['syllabus_items']),
        taskCount: _listLength(cleanTables['tasks']),
        focusCount: _listLength(cleanTables['focus_sessions']),
        exportedAt: exportedAt,
      ),
    );
  }

  static Future<String> exportWeeklyTimetableJson() async {
    final slots = await DatabaseHelper.instance.getAllActiveRegularSlots();
    slots.sort((a, b) {
      final dayA = _weekDays.indexOf(a.dayOfWeek);
      final dayB = _weekDays.indexOf(b.dayOfWeek);
      if (dayA != dayB) return dayA.compareTo(dayB);
      return a.startTime.compareTo(b.startTime);
    });

    final lecturesList = slots.map((slot) {
      return {
        'day': slot.dayOfWeek,
        'subject_name': slot.subjectName,
        'start_time': slot.startTime,
        'end_time': slot.endTime,
      };
    }).toList();

    final payload = {
      'type': 'weekly_timetable',
      'version': 1,
      'exported_at': DateTime.now().toIso8601String(),
      'lectures': lecturesList,
    };
    return const JsonEncoder.withIndent('  ').convert(payload);
  }

  static Future<String> exportFullBackupJson() async {
    final prefs = await SharedPreferences.getInstance();
    final tables = await DatabaseHelper.instance.exportFullDatabaseMap();

    final payload = {
      'type': 'study_tracker_backup',
      'app': 'Study Tracker',
      'schema_version': 3,
      'exported_at': DateTime.now().toIso8601String(),
      'profile': {
        'profile_setup_done': prefs.getBool('profile_setup_done') ?? false,
        'user_name': prefs.getString('user_name') ?? '',
        'greeting_prefix': prefs.getString('greeting_prefix') ?? '',
        'semester': prefs.getInt('semester') ?? 1,
        'is_dark_mode': prefs.getBool('is_dark_mode') ?? false,
        'reminder_days_before': prefs.getInt('reminder_days_before') ?? 3,
        'notifications_enabled': prefs.getBool('notifications_enabled') ?? true,
      },
      'tables': tables,
    };
    return const JsonEncoder.withIndent('  ').convert(payload);
  }

  static int _readInt(dynamic value, int fallback) {
    if (value is int) return value;
    if (value is num) return value.toInt();
    if (value is String) return int.tryParse(value) ?? fallback;
    return fallback;
  }

  static bool _readBool(dynamic value, bool fallback) {
    if (value is bool) return value;
    if (value is int) return value != 0;
    if (value is String) return value.toLowerCase() == 'true';
    return fallback;
  }

  static Future<RestoredProfileValues> applyFullBackup(
    ParsedBackupData backup,
  ) async {
    await DatabaseHelper.instance.restoreFullDatabaseMap(backup.tables);

    final prefs = await SharedPreferences.getInstance();
    final profile = backup.profile;

    final userName = (profile['user_name'] ?? prefs.getString('user_name') ?? '')
        .toString();
    final greetingPrefix =
        (profile['greeting_prefix'] ?? prefs.getString('greeting_prefix') ?? '')
            .toString();
    var semester = _readInt(profile['semester'], prefs.getInt('semester') ?? 1);
    if (semester < 1) semester = 1;
    if (semester > 8) semester = 8;

    final isDarkMode = _readBool(
      profile['is_dark_mode'],
      prefs.getBool('is_dark_mode') ?? false,
    );
    final setupDone = _readBool(
      profile['profile_setup_done'],
      userName.trim().isNotEmpty ||
          (prefs.getBool('profile_setup_done') ?? false),
    );

    var reminderDays = _readInt(
      profile['reminder_days_before'],
      prefs.getInt('reminder_days_before') ?? 3,
    );
    if (reminderDays < 1) reminderDays = 1;
    if (reminderDays > 5) reminderDays = 5;

    final notificationsEnabled = _readBool(
      profile['notifications_enabled'],
      prefs.getBool('notifications_enabled') ?? true,
    );

    await prefs.setBool('profile_setup_done', setupDone);
    await prefs.setString('user_name', userName);
    await prefs.setString('greeting_prefix', greetingPrefix);
    await prefs.setInt('semester', semester);
    await prefs.setBool('is_dark_mode', isDarkMode);
    await prefs.setInt('reminder_days_before', reminderDays);
    await prefs.setBool('notifications_enabled', notificationsEnabled);

    final tasks = await DatabaseHelper.instance.getAllTasks();
    await NotificationService.instance.rescheduleAllTasks(tasks);

    return RestoredProfileValues(
      userName: userName,
      greetingPrefix: greetingPrefix,
      semester: semester,
      isDarkMode: isDarkMode,
      profileSetupDone: setupDone,
    );
  }
}
