import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';

import '../db/database_helper.dart';
import '../models/study_models.dart';
import 'notification_service.dart';

typedef RawMap = Map<dynamic, dynamic>;
typedef StringList = List<String>;
typedef StringSet = Set<String>;
typedef IntList = List<int>;
typedef StringIntMap = Map<String, int>;
typedef WeeklyEntryList = List<WeeklyImportEntry>;
typedef ExamList = List<ExamSeedRow>;
typedef GroupOptionList = List<ImportGroupOption>;

enum ImportKind { weeklyTimetable, examTimetable, fullBackup }

class _TimePair {
  final String start;
  final String end;
  const _TimePair(this.start, this.end);
}

class _CleanedSubjectInfo {
  final String name;
  final String batch;
  final String typeHint;
  const _CleanedSubjectInfo(this.name, this.batch, this.typeHint);
}

class WeeklyImportEntry {
  final String dayOfWeek;
  final String subjectName;
  final String startTime;
  final String endTime;
  String sessionType; // 'lecture' | 'practical' | 'tutorial'
  final String batch;
  int splitSize; // 1 = whole class, 2/3/4 = parallel split slot

  WeeklyImportEntry({
    required this.dayOfWeek,
    required this.subjectName,
    required this.startTime,
    required this.endTime,
    required this.sessionType,
    required this.batch,
    this.splitSize = 1,
  });

  String get formattedSubjectName {
    final clean = subjectName.trim();
    if (sessionType == 'practical') {
      final hasWord = RegExp(
        r'\b(prac|practical|lab|laboratory|workshop|studio|clinical|clinic|ward|posting)\b',
        caseSensitive: false,
      ).hasMatch(clean);
      return hasWord ? clean : clean + ' (Prac)';
    }
    if (sessionType == 'tutorial') {
      final hasWord = RegExp(
        r'\b(tut|tutorial|recitation)\b',
        caseSensitive: false,
      ).hasMatch(clean);
      return hasWord ? clean : clean + ' (Tut)';
    }
    return clean;
  }

  TimetableSlot toTimetableSlot() {
    return TimetableSlot(
      dayOfWeek: dayOfWeek,
      subjectCode: '',
      subjectName: formattedSubjectName,
      startTime: startTime,
      endTime: endTime,
      isExtra: false,
      isActive: true,
    );
  }
}

class _CollectedEntries {
  final WeeklyEntryList weeklyEntries = [];
  final ExamList examRows = [];
  int get totalCount => weeklyEntries.length + examRows.length;
}

class ImportGroupOption {
  final String label;
  final WeeklyEntryList weeklyEntries;
  final ExamList examRows;

  const ImportGroupOption({
    required this.label,
    this.weeklyEntries = const [],
    this.examRows = const [],
  });

  int get count =>
      weeklyEntries.isNotEmpty ? weeklyEntries.length : examRows.length;
}

class ParsedBackupData {
  final JsonMap profile;
  final JsonMap tables;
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
  final WeeklyEntryList weeklyEntries;
  final ExamList examRows;
  final GroupOptionList groupOptions;
  final ParsedBackupData? backupData;
  final String? errorMessage;

  const ParsedImportResult({
    this.kind,
    this.weeklyEntries = const [],
    this.examRows = const [],
    this.groupOptions = const [],
    this.backupData,
    this.errorMessage,
  });

  bool get isValid => errorMessage == null && kind != null;
  bool get needsGroupSelection => groupOptions.length >= 2;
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
  static const StringList _weekDays = [
    'Monday', 'Tuesday', 'Wednesday', 'Thursday', 'Friday', 'Saturday', 'Sunday',
  ];

  static const StringSet _wrapperKeys = {
    'type', 'lectures', 'weekly_timetable', 'weekly', 'timetable', 'schedule',
    'classes', 'regular_classes', 'slots', 'days', 'week', 'data', 'result',
    'output', 'response', 'items', 'entries', 'records', 'exams',
    'exam_timetable', 'exam_schedule', 'exam', 'tests', 'papers', 'subjects',
    'sessions', 'rounds', 'sections', 'rows', 'list', 'details', 'calendar',
    'branches', 'divisions', 'departments', 'batches', 'time_slots', 'periods',
  };

  static const StringSet _skipSubjectValues = {
    '', '-', '--', '---', '–', '—', 'n/a', 'na', 'none', 'null', 'nil',
    'free', 'free period', 'no class', 'no lecture', 'no exam', 'holiday',
    'break', 'tea break', 'lunch break', 'short break', 'long break',
    'recess', 'lunch', 'tea', 'passing', 'buffer',
  };

  static const StringIntMap _monthMap = {
    'jan': 1, 'january': 1, 'feb': 2, 'february': 2, 'mar': 3, 'march': 3,
    'apr': 4, 'april': 4, 'may': 5, 'jun': 6, 'june': 6, 'jul': 7, 'july': 7,
    'aug': 8, 'august': 8, 'sep': 9, 'sept': 9, 'september': 9, 'oct': 10,
    'october': 10, 'nov': 11, 'november': 11, 'dec': 12, 'december': 12,
  };

  static const String _detailsPlaceholder =
      'My details: [Optional - fill Program/Branch, Section/Division, Roll/ID, Group/Batch, or Electives]';

  static const String universalGeminiPrompt = '''
Read the attached college or university timetable image/PDF and return ONLY valid JSON (no extra commentary, no nested wrapper objects).
My details: [Optional - fill Program/Branch, Section/Division, Roll/ID, Group/Batch, or Electives]

First detect the schedule type:
1) REGULAR CLASS SCHEDULE (weekdays like Mon-Sun, MWF, TTh, or slot/cycle grids):
   Use "type": "weekly_timetable" with ONE flat top-level "lectures" array (do NOT group by day, batch, or slot).
   - Resolve legends: expand course abbreviations/codes using any table or legend on the sheet. For slot/cycle systems (e.g., A1/B2/TA1/PB3), map each slot to its actual course if listed.
   - Expand multi-day labels (e.g., MWF, TTh, Mon/Wed/Fri) into separate objects, one per weekday.
   - Skip breaks (tea, lunch, recess), blank/"--" cells, and passing intervals.
   - Merge consecutive identical lab/practical/workshop blocks into one start_time and end_time.
   - MIXED 2-PART / 3-PART / 4-PART SPLITS: check EVERY cell independently! Some practicals divide the class into 3 groups (e.g., G1/G2/G3) while other practicals/workshops divide the same class into 2 groups (e.g., G1/G2) using DIFFERENT roll/ID ranges. One student can be G2 in a 3-part lab and G1 in a 2-part lab!
     * Match slash-separated courses to slash-separated groups by position (1st course = 1st group, 2nd = 2nd, 3rd = 3rd).
     * If my Roll/ID number is given above, check EACH separate batch legend independently to pick my right group for 2-part vs 3-part cells.
     * If my Roll/ID is NOT given (or uncertain), emit separate objects for each group with its own "batch" field so the app lets me choose separately for 2-part vs 3-part splits.
   - Classify "session_type" accurately even if the sheet never writes "Practical":
     * "practical": lab/PR/P/workshop/studio/clinic/ward/posting/practicum/fieldwork tag, OR lab/studio room code, OR a group-split block lasting 1.5-3+ hours, OR a group-split lab/coding/science/applied course.
     * "tutorial": tutorial/tut/T/recitation/problem-solving tag, OR a 1-hour group-split theory/math/discussion session.
     * "lecture": regular whole-class theory period with no group split.
   - Keep "subject_name" clean (do NOT append group codes, "(Lab)", or course codes). Put group/batch ONLY in "batch" ("" for whole-class).
   - Use full English weekday ("Monday".."Sunday") and 24-hour "HH:mm" times.
   Format:
   {
     "type": "weekly_timetable",
     "lectures": [
       {"day": "Monday", "subject_name": "Physics", "start_time": "09:00", "end_time": "10:00", "session_type": "lecture", "batch": ""},
       {"day": "Monday", "subject_name": "Chemistry", "start_time": "10:15", "end_time": "12:15", "session_type": "practical", "batch": "G1"}
     ]
   }

2) DATED EXAM SCHEDULE (calendar dates for mid-terms, finals, unit tests, quizzes, practical exams):
   Use "type": "exam_timetable" with ONE flat top-level "exams" array (do NOT group by exam round or program).
   - Keep ONLY my program/branch column if specified. Skip blank/"--" cells.
   - If a cell prints its own time (e.g., in brackets), use that time instead of the row time and strip the time from subject_name.
   - Use "YYYY-MM-DD" for date and 24-hour "HH:mm" for times.
   Format:
   {
     "type": "exam_timetable",
     "exams": [
       {"exam_name": "Mid-Term 1", "date": "2027-02-10", "subject_name": "Data Structures", "start_time": "10:00", "end_time": "11:30"}
     ]
   }
''';

  static String buildGeminiPrompt({
    String branch = '',
    String division = '',
    String rollNo = '',
    String batch = '',
    String notes = '',
  }) {
    final StringList details = [];
    if (branch.trim().isNotEmpty) {
      details.add('Program/Branch = ' + branch.trim());
    }
    if (division.trim().isNotEmpty) {
      details.add('Section/Division = ' + division.trim());
    }
    if (rollNo.trim().isNotEmpty) {
      details.add('Roll/ID = ' + rollNo.trim());
    }
    if (batch.trim().isNotEmpty) {
      details.add('Group/Batch = ' + batch.trim());
    }
    if (notes.trim().isNotEmpty) {
      details.add('Electives/Notes = ' + notes.trim());
    }
    final line = details.isEmpty
        ? 'My details: [Not specified - keep separate "batch" tags where cells split into 2, 3, or more groups, and label lecture vs practical vs tutorial]'
        : 'My details: ' + details.join(', ');
    return universalGeminiPrompt.replaceFirst(_detailsPlaceholder, line);
  }

  static String buildShareableTimetableMessage(String jsonText) {
    return [
      'Study Tracker Timetable (Ready to Import)',
      'How to use: Open Study Tracker -> Settings -> Import Timetable / Exam JSON -> Paste this entire message.',
      '',
      jsonText,
    ].join('\n');
  }

  static void annotateSplitSizes(WeeklyEntryList entries) {
    final n = entries.length;
    for (final e in entries) {
      e.splitSize = 1;
    }
    final List<bool> visited = List<bool>.filled(n, false);
    for (int i = 0; i < n; i++) {
      if (visited[i]) continue;
      final IntList cluster = [];
      final IntList queue = [i];
      visited[i] = true;
      while (queue.isNotEmpty) {
        final cur = queue.removeLast();
        cluster.add(cur);
        final ce = entries[cur];
        final cStart = _toMinutes(ce.startTime);
        final cEnd = _toMinutes(ce.endTime);
        for (int j = 0; j < n; j++) {
          if (visited[j]) continue;
          final oe = entries[j];
          if (oe.dayOfWeek != ce.dayOfWeek) continue;
          final oStart = _toMinutes(oe.startTime);
          final oEnd = _toMinutes(oe.endTime);
          if (cStart < oEnd && oStart < cEnd) {
            visited[j] = true;
            queue.add(j);
          }
        }
      }
      if (cluster.length >= 2) {
        final StringSet batches = {};
        for (final idx in cluster) {
          final b = entries[idx].batch;
          if (b.isNotEmpty) batches.add(b);
        }
        final size = batches.length >= 2 ? batches.length : cluster.length;
        for (final idx in cluster) {
          entries[idx].splitSize = size;
        }
      }
    }
  }

  static int countOverlappingSlots(WeeklyEntryList entries) {
    final n = entries.length;
    final List<bool> visited = List<bool>.filled(n, false);
    var overlapCount = 0;
    for (int i = 0; i < n; i++) {
      if (visited[i]) continue;
      var members = 0;
      final IntList queue = [i];
      visited[i] = true;
      while (queue.isNotEmpty) {
        final cur = queue.removeLast();
        members++;
        final ce = entries[cur];
        final cStart = _toMinutes(ce.startTime);
        final cEnd = _toMinutes(ce.endTime);
        for (int j = 0; j < n; j++) {
          if (visited[j]) continue;
          final oe = entries[j];
          if (oe.dayOfWeek != ce.dayOfWeek) continue;
          final oStart = _toMinutes(oe.startTime);
          final oEnd = _toMinutes(oe.endTime);
          if (cStart < oEnd && oStart < cEnd) {
            visited[j] = true;
            queue.add(j);
          }
        }
      }
      if (members >= 2) overlapCount++;
    }
    return overlapCount;
  }

  static String _sanitizeRawJson(String raw) {
    var text = raw
        .replaceAll('\uFEFF', '')
        .replaceAll('\u200B', '')
        .replaceAll('\u200C', '')
        .replaceAll('\u200D', '')
        .replaceAll('\u201C', '"')
        .replaceAll('\u201D', '"')
        .trim();
    if (text.contains('```')) {
      final fenceStart = text.indexOf('```');
      final afterOpen = text.indexOf('\n', fenceStart);
      final fenceEnd = text.lastIndexOf('```');
      if (afterOpen != -1 && fenceEnd > afterOpen) {
        text = text.substring(afterOpen + 1, fenceEnd).trim();
      }
    }
    final firstBrace = text.indexOf('{');
    final firstBracket = text.indexOf('[');
    var start = -1;
    var end = -1;
    if (firstBrace != -1 && (firstBracket == -1 || firstBrace < firstBracket)) {
      start = firstBrace;
      end = text.lastIndexOf('}');
    } else if (firstBracket != -1) {
      start = firstBracket;
      end = text.lastIndexOf(']');
    }
    return (start != -1 && end > start)
        ? text.substring(start, end + 1).trim()
        : text;
  }

  static dynamic _safeJsonDecode(String raw) {
    final cleaned = _sanitizeRawJson(raw);
    if (cleaned.isEmpty) return null;
    try {
      return jsonDecode(cleaned);
    } catch (_) {
      final fixed = cleaned.replaceAllMapped(
        RegExp(r',\s*([}\]])'),
        (Match m) => m.group(1) ?? '',
      );
      try {
        return jsonDecode(fixed);
      } catch (_) {
        return null;
      }
    }
  }

  static String? _normalizeDay(String raw) {
    final c = raw.trim().toLowerCase().replaceAll('.', '');
    if (RegExp(r'^(monday|mon)$').hasMatch(c)) return 'Monday';
    if (RegExp(r'^(tuesday|tues|tue|tu)$').hasMatch(c)) return 'Tuesday';
    if (RegExp(r'^(wednesday|wed)$').hasMatch(c)) return 'Wednesday';
    if (RegExp(r'^(thursday|thurs|thur|thu|th)$').hasMatch(c)) return 'Thursday';
    if (RegExp(r'^(friday|fri)$').hasMatch(c)) return 'Friday';
    if (RegExp(r'^(saturday|sat|sa)$').hasMatch(c)) return 'Saturday';
    if (RegExp(r'^(sunday|sun|su)$').hasMatch(c)) return 'Sunday';
    return null;
  }

  static StringList _expandDays(String raw) {
    final trimmed = raw.trim();
    if (trimmed.isEmpty) return const [];

    final single = _normalizeDay(trimmed);
    if (single != null) return [single];

    final compact = trimmed.toLowerCase().replaceAll(RegExp(r'[\s.]+'), '');
    if (compact == 'mwf') return const ['Monday', 'Wednesday', 'Friday'];
    if (compact == 'mw') return const ['Monday', 'Wednesday'];
    if (compact == 'wf') return const ['Wednesday', 'Friday'];
    if (compact == 'tth' || compact == 'tuth' || compact == 'tr') {
      return const ['Tuesday', 'Thursday'];
    }
    if (compact == 'mtwrf' || compact == 'mtwthf' || compact == 'mtwtf') {
      return const ['Monday', 'Tuesday', 'Wednesday', 'Thursday', 'Friday'];
    }

    final rangeMatch = RegExp(
      r'^([a-z.]+)\s*(?:-|–|—|to|thru|through)\s*([a-z.]+)$',
      caseSensitive: false,
    ).firstMatch(trimmed);
    if (rangeMatch != null) {
      final startDay = _normalizeDay(rangeMatch.group(1) ?? '');
      final endDay = _normalizeDay(rangeMatch.group(2) ?? '');
      if (startDay != null && endDay != null) {
        final sIdx = _weekDays.indexOf(startDay);
        final eIdx = _weekDays.indexOf(endDay);
        if (sIdx != -1 && eIdx != -1 && eIdx >= sIdx) {
          return _weekDays.sublist(sIdx, eIdx + 1);
        }
      }
    }

    if (RegExp(r'[/,&|]').hasMatch(trimmed)) {
      final StringList result = [];
      for (final token in trimmed.split(RegExp(r'\s*[/,&|]\s*'))) {
        final d = _normalizeDay(token);
        if (d != null && !result.contains(d)) result.add(d);
      }
      if (result.isNotEmpty) return result;
    }

    return const [];
  }

  static String? _makeIsoDate(int year, int month, int day) {
    final y = year < 100 ? year + 2000 : year;
    if (month < 1 || month > 12 || day < 1 || day > 31) return null;
    final dt = DateTime(y, month, day);
    if (dt.year != y || dt.month != month || dt.day != day) return null;
    return [
      y.toString().padLeft(4, '0'),
      month.toString().padLeft(2, '0'),
      day.toString().padLeft(2, '0'),
    ].join('-');
  }

  static String? _normalizeDate(String raw) {
    final c = raw.trim();
    if (c.isEmpty) return null;
    final iso = RegExp(r'^(\d{4})[-/.](\d{1,2})[-/.](\d{1,2})').firstMatch(c);
    if (iso != null) {
      final y = int.tryParse(iso.group(1) ?? '');
      final m = int.tryParse(iso.group(2) ?? '');
      final d = int.tryParse(iso.group(3) ?? '');
      if (y != null && m != null && d != null) return _makeIsoDate(y, m, d);
    }
    final dmy = RegExp(r'^(\d{1,2})[-/.](\d{1,2})[-/.](\d{2,4})$').firstMatch(c);
    if (dmy != null) {
      final d = int.tryParse(dmy.group(1) ?? '');
      final m = int.tryParse(dmy.group(2) ?? '');
      final y = int.tryParse(dmy.group(3) ?? '');
      if (y != null && m != null && d != null) return _makeIsoDate(y, m, d);
    }
    final lower = c.toLowerCase().replaceAll(',', ' ');
    final dMonY =
        RegExp(r'(\d{1,2})[\s-]+([a-z]{3,9})[\s-]+(\d{2,4})').firstMatch(lower);
    if (dMonY != null) {
      final d = int.tryParse(dMonY.group(1) ?? '');
      final m = _monthMap[dMonY.group(2) ?? ''];
      final y = int.tryParse(dMonY.group(3) ?? '');
      if (y != null && m != null && d != null) return _makeIsoDate(y, m, d);
    }
    final monDY =
        RegExp(r'([a-z]{3,9})[\s-]+(\d{1,2})[\s-]+(\d{2,4})').firstMatch(lower);
    if (monDY != null) {
      final m = _monthMap[monDY.group(1) ?? ''];
      final d = int.tryParse(monDY.group(2) ?? '');
      final y = int.tryParse(monDY.group(3) ?? '');
      if (y != null && m != null && d != null) return _makeIsoDate(y, m, d);
    }
    return null;
  }

  static String _cleanTimeText(String raw) {
    return raw
        .trim()
        .toLowerCase()
        .replaceAll(RegExp(r'a\s+m(?=\b|$)'), 'am')
        .replaceAll(RegExp(r'p\s+m(?=\b|$)'), 'pm')
        .replaceAll(RegExp(r'\s+'), ' ');
  }

  static int? _rawHourMinute(String token) {
    final c = _cleanTimeText(token);
    final hm = RegExp(r'^(\d{1,2})[:.](\d{2})\s*(am|pm)?$').firstMatch(c);
    if (hm != null) {
      var h = int.tryParse(hm.group(1) ?? '');
      final m = int.tryParse(hm.group(2) ?? '');
      final s = hm.group(3);
      if (h == null || m == null || m < 0 || m > 59) return null;
      if (s == 'pm' && h < 12) h += 12;
      if (s == 'am' && h == 12) h = 0;
      if (h < 0 || h > 23) return null;
      return h * 60 + m;
    }
    final hOnly = RegExp(r'^(\d{1,2})\s*(am|pm)$').firstMatch(c);
    if (hOnly != null) {
      var h = int.tryParse(hOnly.group(1) ?? '');
      final s = hOnly.group(2);
      if (h == null) return null;
      if (s == 'pm' && h < 12) h += 12;
      if (s == 'am' && h == 12) h = 0;
      if (h < 0 || h > 23) return null;
      return h * 60;
    }
    return null;
  }

  static String? _suffixOf(String token) {
    final c = _cleanTimeText(token);
    if (c.endsWith('am')) return 'am';
    if (c.endsWith('pm')) return 'pm';
    return null;
  }

  static String _formatMinutes(int total) {
    final safe = total < 0 ? 0 : (total > 1439 ? 1439 : total);
    return [
      (safe ~/ 60).toString().padLeft(2, '0'),
      (safe % 60).toString().padLeft(2, '0'),
    ].join(':');
  }

  static int _toMinutes(String hhmm) {
    final p = hhmm.split(':');
    if (p.length != 2) return 0;
    return (int.tryParse(p[0]) ?? 0) * 60 + (int.tryParse(p[1]) ?? 0);
  }

  static String? _normalizeTime(String raw) {
    final mins = _rawHourMinute(raw);
    return mins == null ? null : _formatMinutes(mins);
  }

  static _TimePair? _parseTimeRange(String raw) {
    final c =
        _cleanTimeText(raw).replaceAll(RegExp(r'\b(to|till|until)\b'), ' - ');
    if (c.isEmpty) return null;
    final pieces = c.split(RegExp(r'\s*[-–—]\s*'));
    if (pieces.length >= 2) {
      final st = pieces[0].trim();
      final et = pieces[1].trim();
      final sSuf = _suffixOf(st);
      final eSuf = _suffixOf(et);
      var sMin = _rawHourMinute(st);
      var eMin = _rawHourMinute(et);
      if (sMin == null) return null;
      if (eMin == null) {
        return _TimePair(_formatMinutes(sMin), _formatMinutes(sMin + 60));
      }
      if (sSuf == null &&
          eSuf == 'pm' &&
          (sMin ~/ 60) < 12 &&
          (sMin + 720) < eMin) {
        sMin += 720;
      }
      if (eMin <= sMin && eSuf == null) {
        final eHr = eMin ~/ 60;
        if (eHr >= 1 && eHr <= 11) eMin += 720;
      }
      if (eMin <= sMin) eMin = sMin + 60;
      return _TimePair(_formatMinutes(sMin), _formatMinutes(eMin));
    }
    final single = _rawHourMinute(c);
    return single == null
        ? null
        : _TimePair(_formatMinutes(single), _formatMinutes(single + 60));
  }

  static _TimePair? _extractTimePair(RawMap map, String contextTimeRange) {
    final startRaw = (map['start_time'] ??
            map['start'] ??
            map['from'] ??
            map['begin'] ??
            '')
        .toString()
        .trim();
    final endRaw = (map['end_time'] ??
            map['end'] ??
            map['to'] ??
            map['finish'] ??
            '')
        .toString()
        .trim();
    final combinedRaw = (map['time'] ??
            map['time_slot'] ??
            map['slot'] ??
            map['timing'] ??
            contextTimeRange)
        .toString()
        .trim();
    if (startRaw.isNotEmpty) {
      if (endRaw.isNotEmpty) {
        final sn = _normalizeTime(startRaw);
        final en = _normalizeTime(endRaw);
        if (sn != null && en != null) {
          final pair = _parseTimeRange([sn, en].join(' - '));
          if (pair != null) return pair;
        }
        return _parseTimeRange([startRaw, endRaw].join(' - '));
      }
      return _parseTimeRange(startRaw);
    }
    return combinedRaw.isEmpty ? null : _parseTimeRange(combinedRaw);
  }

  static bool _isValidSubjectName(String raw) {
    final c = raw.trim().toLowerCase().replaceAll(RegExp(r'\s+'), ' ');
    if (_skipSubjectValues.contains(c)) return false;
    return !(c.contains('tea break') ||
        c.contains('lunch break') ||
        c.contains('short break') ||
        c == 'recess');
  }

  static String _readSubjectName(RawMap map) {
    return (map['subject_name'] ??
            map['subject'] ??
            map['course_name'] ??
            map['course'] ??
            map['paper_name'] ??
            map['paper'] ??
            map['title'] ??
            map['name'] ??
            '')
        .toString()
        .trim();
  }

  static String _normalizeBatch(String raw) {
    var b = raw.trim().toUpperCase();
    if (b.isEmpty) return '';
    if (b == 'ALL' ||
        b == 'NONE' ||
        b == 'N/A' ||
        b == 'NA' ||
        b == '-' ||
        b == '--') {
      return '';
    }
    b = b.replaceFirst(
      RegExp(r'^(BATCH|GRP|GROUP|SEC|SECTION|TEAM)\s*[:#-]?\s*'),
      '',
    );
    return b.trim();
  }

  static String _normalizeSessionType(String raw) {
    final c = raw.trim().toLowerCase();
    if (c.isEmpty ||
        c == 'weekly_timetable' ||
        c == 'exam_timetable' ||
        c == 'study_tracker_backup') {
      return '';
    }
    if (RegExp(
          r'^(practical|prac|pr|p|lab|laboratory|workshop|ws|studio|clinic|clinical|ward|posting|practicum)$',
        ).hasMatch(c) ||
        c.contains('pract') ||
        c.contains('lab') ||
        c.contains('clinic') ||
        c.contains('studio')) {
      return 'practical';
    }
    if (RegExp(r'^(tutorial|tut|tu|t|recitation)$').hasMatch(c) ||
        c.contains('tut') ||
        c.contains('recit')) {
      return 'tutorial';
    }
    if (RegExp(r'^(lecture|lec|l|theory|th|class|seminar)$').hasMatch(c) ||
        c.contains('lect')) {
      return 'lecture';
    }
    return '';
  }

  static _CleanedSubjectInfo _cleanSubjectAndBatch(
    String rawSubject,
    String explicitBatch,
  ) {
    var name = rawSubject.trim();
    var batch = _normalizeBatch(explicitBatch);
    var typeHint = '';

    final kwParen = RegExp(
      r'\s*[\(\[]\s*(?:batch|grp|group|sec|section|team)\s*[:#-]?\s*([A-Za-z0-9]{1,5})\s*[\)\]]',
      caseSensitive: false,
    );
    final m1 = kwParen.firstMatch(name);
    if (m1 != null) {
      if (batch.isEmpty) batch = _normalizeBatch(m1.group(1) ?? '');
      name = name.replaceFirst(m1.group(0) ?? '', '').trim();
    }

    final kwTrail = RegExp(
      r'\s*(?:[-–—]\s*)?\b(?:batch|grp|group|team)\s*[:#-]?\s*([A-Za-z0-9]{1,5})\s*$',
      caseSensitive: false,
    );
    final m2 = kwTrail.firstMatch(name);
    if (m2 != null && m2.start > 0) {
      if (batch.isEmpty) batch = _normalizeBatch(m2.group(1) ?? '');
      name = name.substring(0, m2.start).trim();
    }

    final shortCode = RegExp(r'\s*[\(\[]\s*([A-Za-z]{1,2}\d{1,2})\s*[\)\]]\s*$');
    final m3 = shortCode.firstMatch(name);
    if (m3 != null && m3.start > 0) {
      if (batch.isEmpty) batch = _normalizeBatch(m3.group(1) ?? '');
      name = name.substring(0, m3.start).trim();
    }

    final pracParen = RegExp(
      r'\s*[\(\[]\s*(?:lab|laboratory|practical|prac|pr|p|studio|clinic|practicum)\s*[\)\]]\s*$',
      caseSensitive: false,
    );
    final tutParen = RegExp(
      r'\s*[\(\[]\s*(?:tutorial|tut|tu|t|recitation)\s*[\)\]]\s*$',
      caseSensitive: false,
    );
    final lecParen = RegExp(
      r'\s*[\(\[]\s*(?:lecture|lec|theory|th|l)\s*[\)\]]\s*$',
      caseSensitive: false,
    );
    if (pracParen.hasMatch(name)) {
      typeHint = 'practical';
      name = name.replaceFirst(pracParen, '').trim();
    } else if (tutParen.hasMatch(name)) {
      typeHint = 'tutorial';
      name = name.replaceFirst(tutParen, '').trim();
    } else if (lecParen.hasMatch(name)) {
      typeHint = 'lecture';
      name = name.replaceFirst(lecParen, '').trim();
    }

    final pracTail = RegExp(
      r'\s+(?:[-–—]\s*)?(?:practical|prac|lab)\s*$',
      caseSensitive: false,
    );
    final tutTail = RegExp(
      r'\s+(?:[-–—]\s*)?(?:tutorial|tut|recitation)\s*$',
      caseSensitive: false,
    );
    final mPrac = pracTail.firstMatch(name);
    final mTut = tutTail.firstMatch(name);
    if (mPrac != null && mPrac.start > 0) {
      if (typeHint.isEmpty) typeHint = 'practical';
      name = name.substring(0, mPrac.start).trim();
    } else if (mTut != null && mTut.start > 0) {
      if (typeHint.isEmpty) typeHint = 'tutorial';
      name = name.substring(0, mTut.start).trim();
    }

    return _CleanedSubjectInfo(
      name.replaceAll(RegExp(r'\s+'), ' ').trim(),
      batch,
      typeHint,
    );
  }

  static String _inferSessionType({
    required String explicitType,
    required String typeHint,
    required String cleanSubject,
    required String batch,
    required String room,
    required int durationMinutes,
  }) {
    final norm = _normalizeSessionType(explicitType);
    if (norm.isNotEmpty) return norm;
    if (typeHint.isNotEmpty) return typeHint;

    final lowerSub = cleanSubject.toLowerCase();
    final lowerRoom = room.toLowerCase();

    if (RegExp(
      r'\b(lab|ws|workshop|studio|drawing\s*hall|clinic|ward|ot|cc[-\s]?\d|sl[-\s]?\d)\b',
    ).hasMatch(lowerRoom)) {
      return 'practical';
    }
    if (RegExp(
      r'\b(lab|laboratory|practical|workshop|studio|clinic|clinical|ward|posting|practicum|field\s*work|drafting|hardware)\b',
    ).hasMatch(lowerSub)) {
      return 'practical';
    }
    if (RegExp(r'\b(tutorial|tut|recitation)\b').hasMatch(lowerSub)) {
      return 'tutorial';
    }
    if (batch.isNotEmpty) {
      if (durationMinutes >= 90) return 'practical';
      if (RegExp(
        r'\b(math|maths|mathematics|calculus|algebra|statistics|discrete|numerical|english|communication|ethics|economics|management|law|history|literature)\b',
      ).hasMatch(lowerSub)) {
        return 'tutorial';
      }
      return 'practical';
    }
    return 'lecture';
  }

  static bool _isExamSectionKey(String rawKey) {
    final c = rawKey.trim().toLowerCase().replaceAll('_', ' ');
    return RegExp(
      r'^(mse|ese|ut|ia|iat|tt|ca|mid\s*sem|mid\s*term|end\s*sem|unit\s*test|term\s*test|final|finals|quiz|prelim|internal|external|exam|test|round)\s*[-–]?\s*(i|ii|iii|iv|1|2|3|4|a|b)?$',
    ).hasMatch(c);
  }

  static bool _isWrapperKey(String k) =>
      _wrapperKeys.contains(k.trim().toLowerCase().replaceAll(' ', '_'));

  static bool _isMetadataKey(String rawKey) {
    const meta = {
      'type', 'version', 'exported_at', 'college', 'university', 'department',
      'semester', 'sem', 'term', 'year', 'academic_year', 'scheme', 'division',
      'branch', 'program', 'batch', 'block', 'room', 'note', 'notes', 'w_e_f',
      'wef', 'effective_from',
    };
    return meta.contains(rawKey.trim().toLowerCase());
  }

  static bool _looksLikeGroupMap(RawMap map) {
    if (map.length < 2) return false;
    var count = 0;
    for (final entry in map.entries) {
      final k = entry.key.toString().trim();
      final v = entry.value;
      if (v is! Map && v is! List) continue;
      if (_isWrapperKey(k) ||
          _isMetadataKey(k) ||
          _isExamSectionKey(k) ||
          _expandDays(k).isNotEmpty ||
          _normalizeDate(k) != null) {
        return false;
      }
      count++;
    }
    return count >= 2;
  }

  static void _collectEntries(
    dynamic node, {
    required _CollectedEntries out,
    String contextDay = '',
    String contextDate = '',
    String contextExamName = '',
    String contextTimeRange = '',
  }) {
    if (node is List) {
      for (final item in node) {
        _collectEntries(
          item,
          out: out,
          contextDay: contextDay,
          contextDate: contextDate,
          contextExamName: contextExamName,
          contextTimeRange: contextTimeRange,
        );
      }
      return;
    }
    if (node is! Map) return;

    final rawDayText = (node['day'] ??
            node['days'] ??
            node['day_of_week'] ??
            node['weekday'] ??
            '')
        .toString()
        .trim();
    final expandedDays = _expandDays(rawDayText);
    final targetDays = expandedDays.isNotEmpty
        ? expandedDays
        : (contextDay.isNotEmpty ? [contextDay] : <String>[]);

    final dateHere = _normalizeDate(
          (node['date'] ?? node['exam_date'] ?? node['day_date'] ?? '')
              .toString(),
        ) ??
        contextDate;
    final rawExam = (node['exam_name'] ??
            node['exam_type'] ??
            node['round'] ??
            node['test_name'] ??
            '')
        .toString()
        .trim();
    final examHere = rawExam.isNotEmpty ? rawExam : contextExamName;

    final hasNested = node.values.any((v) => v is List || v is Map);
    final subjectRaw = _readSubjectName(node);

    if (!hasNested && subjectRaw.isNotEmpty) {
      if (!_isValidSubjectName(subjectRaw)) return;
      var workingSubject = subjectRaw;
      String? embeddedTime;
      final bm =
          RegExp(r'\(([^)]*\d{1,2}[:.]\d{2}[^)]*)\)').firstMatch(workingSubject);
      if (bm != null) {
        embeddedTime = bm.group(1);
        workingSubject =
            workingSubject.replaceFirst(bm.group(0) ?? '', '').trim();
      }
      if (!_isValidSubjectName(workingSubject)) return;

      final pair =
          (embeddedTime != null ? _parseTimeRange(embeddedTime) : null) ??
              _extractTimePair(node, contextTimeRange);

      if (dateHere.isNotEmpty) {
        final p = pair ?? const _TimePair('09:00', '10:00');
        out.examRows.add(ExamSeedRow(
          examName: examHere,
          date: dateHere,
          subjectName: workingSubject,
          startTime: p.start,
          endTime: p.end,
        ));
      } else if (targetDays.isNotEmpty && pair != null) {
        final explicitBatch = (node['batch'] ??
                node['practical_batch'] ??
                node['lab_batch'] ??
                node['group'] ??
                node['team'] ??
                '')
            .toString();
        final explicitType = (node['session_type'] ??
                node['lecture_type'] ??
                node['class_type'] ??
                node['slot_type'] ??
                node['category'] ??
                node['mode'] ??
                node['kind'] ??
                node['format'] ??
                node['type'] ??
                '')
            .toString();
        final room =
            (node['room'] ?? node['lab'] ?? node['venue'] ?? '').toString();
        final cleaned = _cleanSubjectAndBatch(workingSubject, explicitBatch);
        if (!_isValidSubjectName(cleaned.name)) return;

        final durationMin = _toMinutes(pair.end) - _toMinutes(pair.start);
        final resolvedType = _inferSessionType(
          explicitType: explicitType,
          typeHint: cleaned.typeHint,
          cleanSubject: cleaned.name,
          batch: cleaned.batch,
          room: room,
          durationMinutes: durationMin,
        );

        for (final dayItem in targetDays) {
          out.weeklyEntries.add(WeeklyImportEntry(
            dayOfWeek: dayItem,
            subjectName: cleaned.name,
            startTime: pair.start,
            endTime: pair.end,
            sessionType: resolvedType,
            batch: cleaned.batch,
          ));
        }
      }
      return;
    }

    final timeHere =
        (node['time'] ?? node['time_slot'] ?? node['timing'] ?? '')
            .toString()
            .trim();
    final nextTime = timeHere.isNotEmpty ? timeHere : contextTimeRange;
    final dayFallback = targetDays.isNotEmpty ? targetDays.first : contextDay;

    for (final entry in node.entries) {
      final k = entry.key.toString().trim();
      final v = entry.value;
      if (v is! List && v is! Map) continue;
      final keyDays = _expandDays(k);
      final keyDate = _normalizeDate(k) ?? dateHere;
      final keyExam = _isExamSectionKey(k) ? k : examHere;
      final keyTime = _parseTimeRange(k) != null ? k : nextTime;

      if (keyDays.length >= 2) {
        for (final kd in keyDays) {
          _collectEntries(
            v,
            out: out,
            contextDay: kd,
            contextDate: keyDate,
            contextExamName: keyExam,
            contextTimeRange: keyTime,
          );
        }
      } else {
        _collectEntries(
          v,
          out: out,
          contextDay: keyDays.length == 1 ? keyDays.first : dayFallback,
          contextDate: keyDate,
          contextExamName: keyExam,
          contextTimeRange: keyTime,
        );
      }
    }
  }

  static _CollectedEntries _dedupeAndSort(_CollectedEntries raw) {
    final clean = _CollectedEntries();
    final StringSet seenW = {};
    for (final s in raw.weeklyEntries) {
      final k = [
        s.dayOfWeek.toLowerCase(),
        s.subjectName.trim().toLowerCase(),
        s.startTime,
        s.endTime,
        s.batch.toLowerCase(),
        s.sessionType,
      ].join('|');
      if (seenW.add(k)) clean.weeklyEntries.add(s);
    }
    clean.weeklyEntries.sort((a, b) {
      final d =
          _weekDays.indexOf(a.dayOfWeek).compareTo(_weekDays.indexOf(b.dayOfWeek));
      if (d != 0) return d;
      final t = a.startTime.compareTo(b.startTime);
      return t != 0 ? t : a.batch.compareTo(b.batch);
    });
    annotateSplitSizes(clean.weeklyEntries);

    final StringSet seenE = {};
    for (final e in raw.examRows) {
      final k = [
        e.examName.trim().toLowerCase(),
        e.date,
        e.subjectName.trim().toLowerCase(),
        e.startTime,
        e.endTime,
      ].join('|');
      if (seenE.add(k)) clean.examRows.add(e);
    }
    clean.examRows.sort((a, b) {
      final d = a.date.compareTo(b.date);
      return d != 0 ? d : a.startTime.compareTo(b.startTime);
    });
    return clean;
  }

  static ImportKind? _decideKind(String explicitType, _CollectedEntries e) {
    if (explicitType == 'exam_timetable' && e.examRows.isNotEmpty) {
      return ImportKind.examTimetable;
    }
    if (explicitType == 'weekly_timetable' && e.weeklyEntries.isNotEmpty) {
      return ImportKind.weeklyTimetable;
    }
    if (e.examRows.isNotEmpty && e.weeklyEntries.isEmpty) {
      return ImportKind.examTimetable;
    }
    if (e.weeklyEntries.isNotEmpty && e.examRows.isEmpty) {
      return ImportKind.weeklyTimetable;
    }
    if (e.examRows.isNotEmpty || e.weeklyEntries.isNotEmpty) {
      return e.examRows.length >= e.weeklyEntries.length
          ? ImportKind.examTimetable
          : ImportKind.weeklyTimetable;
    }
    return null;
  }

  static GroupOptionList _findMultiGroupOptions(
    RawMap map, {
    required String explicitType,
  }) {
    if (_looksLikeGroupMap(map)) {
      final GroupOptionList options = [];
      for (final entry in map.entries) {
        final k = entry.key.toString().trim();
        final v = entry.value;
        if (v is! Map && v is! List) continue;
        if (_isMetadataKey(k) || _isWrapperKey(k)) continue;
        final col = _CollectedEntries();
        _collectEntries(v, out: col);
        final cleaned = _dedupeAndSort(col);
        if (cleaned.totalCount == 0) continue;
        final picked = _decideKind(explicitType, cleaned);
        if (picked == ImportKind.examTimetable) {
          options.add(ImportGroupOption(label: k, examRows: cleaned.examRows));
        } else if (picked == ImportKind.weeklyTimetable) {
          options.add(
            ImportGroupOption(label: k, weeklyEntries: cleaned.weeklyEntries),
          );
        }
      }
      if (options.length >= 2) return options;
    }
    for (final entry in map.entries) {
      final k = entry.key.toString().trim();
      final v = entry.value;
      if (v is Map && _isWrapperKey(k)) {
        final nested = _findMultiGroupOptions(v, explicitType: explicitType);
        if (nested.length >= 2) return nested;
      }
    }
    return const [];
  }

  static ParsedImportResult parseJsonInput(String rawInput) {
    if (rawInput.trim().isEmpty) {
      return const ParsedImportResult(
        errorMessage: 'Paste a JSON file or shared timetable message first.',
      );
    }
    final decoded = _safeJsonDecode(rawInput);
    if (decoded == null) {
      return const ParsedImportResult(
        errorMessage:
            'Could not read JSON. Make sure you copied the FULL output (from the first "{" to the last "}").',
      );
    }
    var explicitType = '';
    if (decoded is Map) {
      explicitType = (decoded['type'] ?? '').toString().trim().toLowerCase();
      if (explicitType == 'study_tracker_backup' ||
          (decoded.containsKey('tables') && decoded['tables'] is Map)) {
        return _parseBackupObject(decoded);
      }
      final groups = _findMultiGroupOptions(decoded, explicitType: explicitType);
      if (groups.length >= 2) {
        return ParsedImportResult(
          kind: groups.first.examRows.isNotEmpty
              ? ImportKind.examTimetable
              : ImportKind.weeklyTimetable,
          groupOptions: groups,
        );
      }
    }
    final raw = _CollectedEntries();
    _collectEntries(decoded, out: raw);
    final entries = _dedupeAndSort(raw);
    final kind = _decideKind(explicitType, entries);
    if (kind == ImportKind.examTimetable) {
      return ParsedImportResult(
        kind: ImportKind.examTimetable,
        examRows: entries.examRows,
      );
    }
    if (kind == ImportKind.weeklyTimetable) {
      return ParsedImportResult(
        kind: ImportKind.weeklyTimetable,
        weeklyEntries: entries.weeklyEntries,
      );
    }
    return const ParsedImportResult(
      errorMessage:
          'No valid lectures or exams found. Use "Copy Universal Prompt" and paste the full JSON.',
    );
  }

  static ParsedImportResult _parseBackupObject(RawMap rawMap) {
    final rawTables = rawMap['tables'];
    if (rawTables is! Map) {
      return const ParsedImportResult(
        errorMessage: 'Backup JSON is missing the "tables" data.',
      );
    }
    final JsonMap cleanTables = {};
    rawTables.forEach((key, value) {
      cleanTables[key.toString()] = value;
    });
    final JsonMap cleanProfile = {};
    final rawProfile = rawMap['profile'];
    if (rawProfile is Map) {
      rawProfile.forEach((key, value) {
        cleanProfile[key.toString()] = value;
      });
    }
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
        exportedAt: (rawMap['exported_at'] ?? '').toString(),
      ),
    );
  }

  static int _listLength(dynamic raw) => raw is List ? raw.length : 0;

  static Future<String> exportWeeklyTimetableJson() async {
    final slots = await DatabaseHelper.instance.getAllActiveRegularSlots();
    slots.sort((a, b) {
      final d =
          _weekDays.indexOf(a.dayOfWeek).compareTo(_weekDays.indexOf(b.dayOfWeek));
      return d != 0 ? d : a.startTime.compareTo(b.startTime);
    });
    final payload = {
      'type': 'weekly_timetable',
      'version': 1,
      'exported_at': DateTime.now().toIso8601String(),
      'lectures': slots.map((s) {
        final cleaned = _cleanSubjectAndBatch(s.subjectName, '');
        return {
          'day': s.dayOfWeek,
          'subject_name': cleaned.name,
          'start_time': s.startTime,
          'end_time': s.endTime,
          'session_type': cleaned.typeHint.isEmpty ? 'lecture' : cleaned.typeHint,
          'batch': cleaned.batch,
        };
      }).toList(),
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

  static int _readInt(dynamic v, int fallback) {
    if (v is int) return v;
    if (v is num) return v.toInt();
    if (v is String) return int.tryParse(v) ?? fallback;
    return fallback;
  }

  static bool _readBool(dynamic v, bool fallback) {
    if (v is bool) return v;
    if (v is int) return v != 0;
    if (v is String) return v.toLowerCase() == 'true';
    return fallback;
  }

  static Future<RestoredProfileValues> applyFullBackup(
    ParsedBackupData backup,
  ) async {
    await DatabaseHelper.instance.restoreFullDatabaseMap(backup.tables);
    final prefs = await SharedPreferences.getInstance();
    final p = backup.profile;
    final userName =
        (p['user_name'] ?? prefs.getString('user_name') ?? '').toString();
    final greetingPrefix =
        (p['greeting_prefix'] ?? prefs.getString('greeting_prefix') ?? '')
            .toString();
    var semester = _readInt(p['semester'], prefs.getInt('semester') ?? 1);
    if (semester < 1) semester = 1;
    if (semester > 8) semester = 8;
    final isDarkMode =
        _readBool(p['is_dark_mode'], prefs.getBool('is_dark_mode') ?? false);
    final setupDone = _readBool(
      p['profile_setup_done'],
      userName.trim().isNotEmpty ||
          (prefs.getBool('profile_setup_done') ?? false),
    );
    var reminderDays = _readInt(
      p['reminder_days_before'],
      prefs.getInt('reminder_days_before') ?? 3,
    );
    if (reminderDays < 1) reminderDays = 1;
    if (reminderDays > 5) reminderDays = 5;
    final notificationsEnabled = _readBool(
      p['notifications_enabled'],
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
// END OF FILE: import_export_service.dart
