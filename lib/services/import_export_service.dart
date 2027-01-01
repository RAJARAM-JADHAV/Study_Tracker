import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';

import '../db/database_helper.dart';
import '../models/study_models.dart';
import 'notification_service.dart';

typedef RawMap = Map<dynamic, dynamic>;
typedef StringList = List<String>;
typedef StringSet = Set<String>;
typedef StringIntMap = Map<String, int>;
typedef TimetableList = List<TimetableSlot>;
typedef ExamList = List<ExamSeedRow>;
typedef GroupOptionList = List<ImportGroupOption>;

enum ImportKind { weeklyTimetable, examTimetable, fullBackup }

class _TimePair {
  final String start;
  final String end;
  const _TimePair(this.start, this.end);
}

class _CollectedEntries {
  final TimetableList weeklySlots = [];
  final ExamList examRows = [];
  int get totalCount => weeklySlots.length + examRows.length;
}

class ImportGroupOption {
  final String label;
  final TimetableList weeklySlots;
  final ExamList examRows;
  const ImportGroupOption({
    required this.label,
    this.weeklySlots = const [],
    this.examRows = const [],
  });
  int get count => weeklySlots.isNotEmpty ? weeklySlots.length : examRows.length;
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
  final TimetableList weeklySlots;
  final ExamList examRows;
  final GroupOptionList groupOptions;
  final ParsedBackupData? backupData;
  final String? errorMessage;

  const ParsedImportResult({
    this.kind,
    this.weeklySlots = const [],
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
    'recess', 'lunch', 'tea',
  };

  static const StringIntMap _monthMap = {
    'jan': 1, 'january': 1, 'feb': 2, 'february': 2, 'mar': 3, 'march': 3,
    'apr': 4, 'april': 4, 'may': 5, 'jun': 6, 'june': 6, 'jul': 7, 'july': 7,
    'aug': 8, 'august': 8, 'sep': 9, 'sept': 9, 'september': 9, 'oct': 10,
    'october': 10, 'nov': 11, 'november': 11, 'dec': 12, 'december': 12,
  };

  static const String universalGeminiPrompt = '''
Read the attached college timetable image and return ONLY valid JSON (no extra text, no nested grouping objects).
My details: Branch = [if applicable], Division = [e.g., Div D], Practical Batch = [e.g., D1], Other Batch (e.g., PCE/WS) = [e.g., D1]

First decide which type of image this is:
1) If it lists weekdays (Mon-Sun) for regular classes, use "type": "weekly_timetable".
   - Put ALL lectures inside ONE flat "lectures" array at the top level (do NOT group by day).
   - Expand short forms (like AM-I, BEEE, CP, PCE, WS, UHV) using the legend/table if present.
   - Skip Tea Break, Lunch Break, Recess, and blank cells.
   - Keep ONLY my Branch, Division, and Batch for lab/practical/tutorial slots.
   - Merge back-to-back lab periods into one start_time and end_time.
   - Use 24-hour time ("HH:mm"). Do NOT include subject codes.
   Format:
   {
     "type": "weekly_timetable",
     "lectures": [
       {"day": "Monday", "subject_name": "Applied Mathematics I", "start_time": "09:00", "end_time": "10:00"}
     ]
   }

2) If it lists specific calendar dates for tests/exams, use "type": "exam_timetable".
   - Put ALL exams (including MSE-I, MSE-II, UT, etc.) inside ONE flat "exams" array at the top level (do NOT group by exam name or branch).
   - Keep ONLY my Branch/Department column. Skip empty or "--" cells.
   - If a cell prints its own time in brackets, use that cell's time instead of the row time, and remove the time from subject_name.
   - Use "YYYY-MM-DD" for date and 24-hour "HH:mm" for times.
   Format:
   {
     "type": "exam_timetable",
     "exams": [
       {"exam_name": "MSE-I", "date": "2027-01-25", "subject_name": "Database Management Systems", "start_time": "10:15", "end_time": "11:00"}
     ]
   }
''';

  static String buildGeminiPrompt({
    String branch = '',
    String division = '',
    String batch = '',
    String extraBatch = '',
  }) {
    final StringList details = [];
    if (branch.trim().isNotEmpty) details.add('Branch = ' + branch.trim());
    if (division.trim().isNotEmpty) details.add('Division = ' + division.trim());
    if (batch.trim().isNotEmpty) details.add('Practical Batch = ' + batch.trim());
    if (extraBatch.trim().isNotEmpty) {
      details.add('Other Batch (PCE/WS/Tutorial) = ' + extraBatch.trim());
    }
    final line = details.isEmpty
        ? 'My details: [Not specified - if multiple branches/divisions exist, keep them clearly separated or use the one I name in chat]'
        : 'My details: ' + details.join(', ');
    return universalGeminiPrompt.replaceFirst(
      'My details: Branch = [if applicable], Division = [e.g., Div D], Practical Batch = [e.g., D1], Other Batch (e.g., PCE/WS) = [e.g., D1]',
      line,
    );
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
    return (start != -1 && end > start) ? text.substring(start, end + 1).trim() : text;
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
    if (RegExp(r'^(tuesday|tues|tue)$').hasMatch(c)) return 'Tuesday';
    if (RegExp(r'^(wednesday|wed)$').hasMatch(c)) return 'Wednesday';
    if (RegExp(r'^(thursday|thurs|thur|thu)$').hasMatch(c)) return 'Thursday';
    if (RegExp(r'^(friday|fri)$').hasMatch(c)) return 'Friday';
    if (RegExp(r'^(saturday|sat)$').hasMatch(c)) return 'Saturday';
    if (RegExp(r'^(sunday|sun)$').hasMatch(c)) return 'Sunday';
    return null;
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
    final dMonY = RegExp(r'(\d{1,2})[\s-]+([a-z]{3,9})[\s-]+(\d{2,4})').firstMatch(lower);
    if (dMonY != null) {
      final d = int.tryParse(dMonY.group(1) ?? '');
      final m = _monthMap[dMonY.group(2) ?? ''];
      final y = int.tryParse(dMonY.group(3) ?? '');
      if (y != null && m != null && d != null) return _makeIsoDate(y, m, d);
    }
    final monDY = RegExp(r'([a-z]{3,9})[\s-]+(\d{1,2})[\s-]+(\d{2,4})').firstMatch(lower);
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

  static String? _normalizeTime(String raw) {
    final mins = _rawHourMinute(raw);
    return mins == null ? null : _formatMinutes(mins);
  }

  static _TimePair? _parseTimeRange(String raw) {
    final c = _cleanTimeText(raw).replaceAll(RegExp(r'\b(to|till|until)\b'), ' - ');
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
      if (eMin == null) return _TimePair(_formatMinutes(sMin), _formatMinutes(sMin + 60));
      if (sSuf == null && eSuf == 'pm' && (sMin ~/ 60) < 12 && (sMin + 720) < eMin) {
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
    return single == null ? null : _TimePair(_formatMinutes(single), _formatMinutes(single + 60));
  }

  static _TimePair? _extractTimePair(RawMap map, String contextTimeRange) {
    final startRaw = (map['start_time'] ?? map['start'] ?? map['from'] ?? map['begin'] ?? '').toString().trim();
    final endRaw = (map['end_time'] ?? map['end'] ?? map['to'] ?? map['finish'] ?? '').toString().trim();
    final combinedRaw = (map['time'] ?? map['time_slot'] ?? map['slot'] ?? map['timing'] ?? contextTimeRange).toString().trim();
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
    return !(c.contains('tea break') || c.contains('lunch break') || c.contains('short break') || c == 'recess');
  }

  static String _readSubjectName(RawMap map) {
    return (map['subject_name'] ?? map['subject'] ?? map['course_name'] ??
            map['course'] ?? map['paper_name'] ?? map['paper'] ?? map['title'] ?? map['name'] ?? '')
        .toString()
        .trim();
  }

  static bool _isExamSectionKey(String rawKey) {
    final c = rawKey.trim().toLowerCase().replaceAll('_', ' ');
    return RegExp(
      r'^(mse|ese|ut|ia|iat|tt|ca|mid\s*sem|mid\s*term|end\s*sem|unit\s*test|term\s*test|prelim|internal|external|exam|test|round)\s*[-–]?\s*(i|ii|iii|iv|1|2|3|4|a|b)?$',
    ).hasMatch(c);
  }

  static bool _isWrapperKey(String k) => _wrapperKeys.contains(k.trim().toLowerCase().replaceAll(' ', '_'));

  static bool _isMetadataKey(String rawKey) {
    const meta = {
      'type', 'version', 'exported_at', 'college', 'department', 'semester',
      'sem', 'year', 'academic_year', 'scheme', 'division', 'branch', 'batch',
      'block', 'room', 'note', 'notes', 'w_e_f', 'wef', 'effective_from',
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
      if (_isWrapperKey(k) || _isMetadataKey(k) || _isExamSectionKey(k) ||
          _normalizeDay(k) != null || _normalizeDate(k) != null) {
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
        _collectEntries(item, out: out, contextDay: contextDay, contextDate: contextDate,
            contextExamName: contextExamName, contextTimeRange: contextTimeRange);
      }
      return;
    }
    if (node is! Map) return;

    final dayHere = _normalizeDay((node['day'] ?? node['day_of_week'] ?? node['weekday'] ?? '').toString()) ?? contextDay;
    final dateHere = _normalizeDate((node['date'] ?? node['exam_date'] ?? node['day_date'] ?? '').toString()) ?? contextDate;
    final rawExam = (node['exam_name'] ?? node['exam_type'] ?? node['round'] ?? node['test_name'] ?? '').toString().trim();
    final examHere = rawExam.isNotEmpty ? rawExam : contextExamName;

    final hasNested = node.values.any((v) => v is List || v is Map);
    final subjectRaw = _readSubjectName(node);

    if (!hasNested && subjectRaw.isNotEmpty) {
      if (!_isValidSubjectName(subjectRaw)) return;
      var cleanSubject = subjectRaw;
      String? embeddedTime;
      final bm = RegExp(r'\(([^)]*\d{1,2}[:.]\d{2}[^)]*)\)').firstMatch(cleanSubject);
      if (bm != null) {
        embeddedTime = bm.group(1);
        cleanSubject = cleanSubject.replaceFirst(bm.group(0) ?? '', '').trim();
      }
      if (!_isValidSubjectName(cleanSubject)) return;
      final pair = (embeddedTime != null ? _parseTimeRange(embeddedTime) : null) ??
          _extractTimePair(node, contextTimeRange);
      if (dateHere.isNotEmpty) {
        final p = pair ?? const _TimePair('09:00', '10:00');
        out.examRows.add(ExamSeedRow(
          examName: examHere, date: dateHere, subjectName: cleanSubject,
          startTime: p.start, endTime: p.end,
        ));
      } else if (dayHere.isNotEmpty && pair != null) {
        out.weeklySlots.add(TimetableSlot(
          dayOfWeek: dayHere, subjectCode: '', subjectName: cleanSubject,
          startTime: pair.start, endTime: pair.end, isExtra: false, isActive: true,
        ));
      }
      return;
    }

    final timeHere = (node['time'] ?? node['time_slot'] ?? node['timing'] ?? '').toString().trim();
    final nextTime = timeHere.isNotEmpty ? timeHere : contextTimeRange;
    for (final entry in node.entries) {
      final k = entry.key.toString().trim();
      final v = entry.value;
      if (v is! List && v is! Map) continue;
      _collectEntries(
        v, out: out,
        contextDay: _normalizeDay(k) ?? dayHere,
        contextDate: _normalizeDate(k) ?? dateHere,
        contextExamName: _isExamSectionKey(k) ? k : examHere,
        contextTimeRange: _parseTimeRange(k) != null ? k : nextTime,
      );
    }
  }

  static _CollectedEntries _dedupeAndSort(_CollectedEntries raw) {
    final clean = _CollectedEntries();
    final StringSet seenW = {};
    for (final s in raw.weeklySlots) {
      final k = [s.dayOfWeek.toLowerCase(), s.subjectName.trim().toLowerCase(), s.startTime, s.endTime].join('|');
      if (seenW.add(k)) clean.weeklySlots.add(s);
    }
    clean.weeklySlots.sort((a, b) {
      final d = _weekDays.indexOf(a.dayOfWeek).compareTo(_weekDays.indexOf(b.dayOfWeek));
      return d != 0 ? d : a.startTime.compareTo(b.startTime);
    });
    final StringSet seenE = {};
    for (final e in raw.examRows) {
      final k = [e.examName.trim().toLowerCase(), e.date, e.subjectName.trim().toLowerCase(), e.startTime, e.endTime].join('|');
      if (seenE.add(k)) clean.examRows.add(e);
    }
    clean.examRows.sort((a, b) {
      final d = a.date.compareTo(b.date);
      return d != 0 ? d : a.startTime.compareTo(b.startTime);
    });
    return clean;
  }

  static ImportKind? _decideKind(String explicitType, _CollectedEntries e) {
    if (explicitType == 'exam_timetable' && e.examRows.isNotEmpty) return ImportKind.examTimetable;
    if (explicitType == 'weekly_timetable' && e.weeklySlots.isNotEmpty) return ImportKind.weeklyTimetable;
    if (e.examRows.isNotEmpty && e.weeklySlots.isEmpty) return ImportKind.examTimetable;
    if (e.weeklySlots.isNotEmpty && e.examRows.isEmpty) return ImportKind.weeklyTimetable;
    if (e.examRows.isNotEmpty || e.weeklySlots.isNotEmpty) {
      return e.examRows.length >= e.weeklySlots.length ? ImportKind.examTimetable : ImportKind.weeklyTimetable;
    }
    return null;
  }

  static GroupOptionList _findMultiGroupOptions(RawMap map, {required String explicitType}) {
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
          options.add(ImportGroupOption(label: k, weeklySlots: cleaned.weeklySlots));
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
      return const ParsedImportResult(errorMessage: 'Paste a JSON file first.');
    }
    final decoded = _safeJsonDecode(rawInput);
    if (decoded == null) {
      return const ParsedImportResult(
        errorMessage: 'Could not read JSON. Make sure you copied the FULL output from Gemini (from the first "{" to the last "}").',
      );
    }
    var explicitType = '';
    if (decoded is Map) {
      explicitType = (decoded['type'] ?? '').toString().trim().toLowerCase();
      if (explicitType == 'study_tracker_backup' || (decoded.containsKey('tables') && decoded['tables'] is Map)) {
        return _parseBackupObject(decoded);
      }
      final groups = _findMultiGroupOptions(decoded, explicitType: explicitType);
      if (groups.length >= 2) {
        return ParsedImportResult(
          kind: groups.first.examRows.isNotEmpty ? ImportKind.examTimetable : ImportKind.weeklyTimetable,
          groupOptions: groups,
        );
      }
    }
    final raw = _CollectedEntries();
    _collectEntries(decoded, out: raw);
    final entries = _dedupeAndSort(raw);
    final kind = _decideKind(explicitType, entries);
    if (kind == ImportKind.examTimetable) {
      return ParsedImportResult(kind: ImportKind.examTimetable, examRows: entries.examRows);
    }
    if (kind == ImportKind.weeklyTimetable) {
      return ParsedImportResult(kind: ImportKind.weeklyTimetable, weeklySlots: entries.weeklySlots);
    }
    return const ParsedImportResult(
      errorMessage: 'No valid lectures or exams found in this JSON. Use "Copy Prompt for Gemini" and paste the full output.',
    );
  }

  static ParsedImportResult _parseBackupObject(RawMap rawMap) {
    final rawTables = rawMap['tables'];
    if (rawTables is! Map) {
      return const ParsedImportResult(errorMessage: 'Backup JSON is missing the "tables" data.');
    }
    final JsonMap cleanTables = {};
    rawTables.forEach((key, value) { cleanTables[key.toString()] = value; });
    final JsonMap cleanProfile = {};
    final rawProfile = rawMap['profile'];
    if (rawProfile is Map) {
      rawProfile.forEach((key, value) { cleanProfile[key.toString()] = value; });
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
      final d = _weekDays.indexOf(a.dayOfWeek).compareTo(_weekDays.indexOf(b.dayOfWeek));
      return d != 0 ? d : a.startTime.compareTo(b.startTime);
    });
    final payload = {
      'type': 'weekly_timetable',
      'version': 1,
      'exported_at': DateTime.now().toIso8601String(),
      'lectures': slots.map((s) => {
        'day': s.dayOfWeek,
        'subject_name': s.subjectName,
        'start_time': s.startTime,
        'end_time': s.endTime,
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

  static Future<RestoredProfileValues> applyFullBackup(ParsedBackupData backup) async {
    await DatabaseHelper.instance.restoreFullDatabaseMap(backup.tables);
    final prefs = await SharedPreferences.getInstance();
    final p = backup.profile;
    final userName = (p['user_name'] ?? prefs.getString('user_name') ?? '').toString();
    final greetingPrefix = (p['greeting_prefix'] ?? prefs.getString('greeting_prefix') ?? '').toString();
    var semester = _readInt(p['semester'], prefs.getInt('semester') ?? 1);
    if (semester < 1) semester = 1;
    if (semester > 8) semester = 8;
    final isDarkMode = _readBool(p['is_dark_mode'], prefs.getBool('is_dark_mode') ?? false);
    final setupDone = _readBool(p['profile_setup_done'], userName.trim().isNotEmpty || (prefs.getBool('profile_setup_done') ?? false));
    var reminderDays = _readInt(p['reminder_days_before'], prefs.getInt('reminder_days_before') ?? 3);
    if (reminderDays < 1) reminderDays = 1;
    if (reminderDays > 5) reminderDays = 5;
    final notificationsEnabled = _readBool(p['notifications_enabled'], prefs.getBool('notifications_enabled') ?? true);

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
