import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';

import '../db/database_helper.dart';
import '../models/study_models.dart';
import 'notification_service.dart';

typedef DynamicList = List<dynamic>;
typedef RawMap = Map<dynamic, dynamic>;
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
  final TimetableList weeklySlots;
  final ExamList examRows;

  _CollectedEntries()
      : weeklySlots = [],
        examRows = [];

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
  static const List<String> _weekDays = [
    'Monday',
    'Tuesday',
    'Wednesday',
    'Thursday',
    'Friday',
    'Saturday',
    'Sunday',
  ];

  static const Set<String> _wrapperKeys = {
    'type',
    'lectures',
    'weekly_timetable',
    'weekly',
    'timetable',
    'schedule',
    'classes',
    'regular_classes',
    'slots',
    'days',
    'week',
    'data',
    'result',
    'output',
    'response',
    'items',
    'entries',
    'records',
    'exams',
    'exam_timetable',
    'exam_schedule',
    'exam',
    'tests',
    'papers',
    'subjects',
    'sessions',
    'rounds',
    'sections',
    'rows',
    'list',
    'details',
    'calendar',
    'branches',
    'divisions',
    'departments',
    'batches',
    'time_slots',
    'periods',
  };

  static const Set<String> _skipSubjectValues = {
    '',
    '-',
    '--',
    '---',
    '–',
    '—',
    'n/a',
    'na',
    'none',
    'null',
    'nil',
    'free',
    'free period',
    'no class',
    'no lecture',
    'no exam',
    'holiday',
    'break',
    'tea break',
    'lunch break',
    'short break',
    'long break',
    'recess',
    'lunch',
    'tea',
  };

  static const Map<String, int> _monthMap = {
    'jan': 1,
    'january': 1,
    'feb': 2,
    'february': 2,
    'mar': 3,
    'march': 3,
    'apr': 4,
    'april': 4,
    'may': 5,
    'jun': 6,
    'june': 6,
    'jul': 7,
    'july': 7,
    'aug': 8,
    'august': 8,
    'sep': 9,
    'sept': 9,
    'september': 9,
    'oct': 10,
    'october': 10,
    'nov': 11,
    'november': 11,
    'dec': 12,
    'december': 12,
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
    final details = <String>[];
    if (branch.trim().isNotEmpty) details.add('Branch = \${branch.trim()}');
    if (division.trim().isNotEmpty) details.add('Division = \${division.trim()}');
    if (batch.trim().isNotEmpty) details.add('Practical Batch = \${batch.trim()}');
    if (extraBatch.trim().isNotEmpty) {
      details.add('Other Batch (PCE/WS/Tutorial) = \${extraBatch.trim()}');
    }

    final detailsLine = details.isEmpty
        ? 'My details: [Not specified — if multiple branches/divisions exist, keep them clearly separated or use the one I name in chat]'
        : 'My details: \${details.join(', ')}';

    return universalGeminiPrompt.replaceFirst(
      'My details: Branch = [if applicable], Division = [e.g., Div D], Practical Batch = [e.g., D1], Other Batch (e.g., PCE/WS) = [e.g., D1]',
      detailsLine,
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

    if (firstBrace != -1 &&
        (firstBracket == -1 || firstBrace < firstBracket)) {
      start = firstBrace;
      end = text.lastIndexOf('}');
    } else if (firstBracket != -1) {
      start = firstBracket;
      end = text.lastIndexOf(']');
    }

    if (start != -1 && end > start) {
      return text.substring(start, end + 1).trim();
    }
    return text;
  }

  static dynamic _safeJsonDecode(String raw) {
    final cleaned = _sanitizeRawJson(raw);
    if (cleaned.isEmpty) return null;
    try {
      return jsonDecode(cleaned);
    } catch (_) {
      final noTrailingCommas =
          cleaned.replaceAll(RegExp(r',\s*([}\]])'), r'$1');
      try {
        return jsonDecode(noTrailingCommas);
      } catch (_) {
        return null;
      }
    }
  }

  static String? _normalizeDay(String raw) {
    final clean = raw.trim().toLowerCase().replaceAll('.', '');
    if (RegExp(r'^(monday|mon)$').hasMatch(clean)) return 'Monday';
    if (RegExp(r'^(tuesday|tues|tue)$').hasMatch(clean)) return 'Tuesday';
    if (RegExp(r'^(wednesday|wed)$').hasMatch(clean)) return 'Wednesday';
    if (RegExp(r'^(thursday|thurs|thur|thu)$').hasMatch(clean)) {
      return 'Thursday';
    }
    if (RegExp(r'^(friday|fri)$').hasMatch(clean)) return 'Friday';
    if (RegExp(r'^(saturday|sat)$').hasMatch(clean)) return 'Saturday';
    if (RegExp(r'^(sunday|sun)$').hasMatch(clean)) return 'Sunday';
    return null;
  }

  static String? _makeIsoDate(int year, int month, int day) {
    var fullYear = year;
    if (fullYear < 100) fullYear += 2000;
    if (month < 1 || month > 12 || day < 1 || day > 31) return null;
    final dt = DateTime(fullYear, month, day);
    if (dt.year != fullYear || dt.month != month || dt.day != day) return null;
    final yStr = fullYear.toString().padLeft(4, '0');
    final mStr = month.toString().padLeft(2, '0');
    final dStr = day.toString().padLeft(2, '0');
    return '$yStr-$mStr-$dStr';
  }

  static String? _normalizeDate(String raw) {
    final clean = raw.trim();
    if (clean.isEmpty) return null;

    // YYYY-MM-DD / YYYY/MM/DD / YYYY.MM.DD
    final isoMatch =
        RegExp(r'^(\d{4})[-/.](\d{1,2})[-/.](\d{1,2})').firstMatch(clean);
    if (isoMatch != null) {
      final y = int.tryParse(isoMatch.group(1) ?? '');
      final m = int.tryParse(isoMatch.group(2) ?? '');
      final d = int.tryParse(isoMatch.group(3) ?? '');
      if (y != null && m != null && d != null) {
        return _makeIsoDate(y, m, d);
      }
    }

    // DD/MM/YYYY or DD-MM-YY
    final dmyMatch =
        RegExp(r'^(\d{1,2})[-/.](\d{1,2})[-/.](\d{2,4})$').firstMatch(clean);
    if (dmyMatch != null) {
      final d = int.tryParse(dmyMatch.group(1) ?? '');
      final m = int.tryParse(dmyMatch.group(2) ?? '');
      final y = int.tryParse(dmyMatch.group(3) ?? '');
      if (y != null && m != null && d != null) {
        return _makeIsoDate(y, m, d);
      }
    }

    // 25 Jan 2027 / 25-Jan-2027 / Monday, 25 January 2027
    final lower = clean.toLowerCase().replaceAll(',', ' ');
    final dMonY =
        RegExp(r'(\d{1,2})[\s-]+([a-z]{3,9})[\s-]+(\d{2,4})').firstMatch(lower);
    if (dMonY != null) {
      final d = int.tryParse(dMonY.group(1) ?? '');
      final m = _monthMap[dMonY.group(2) ?? ''];
      final y = int.tryParse(dMonY.group(3) ?? '');
      if (y != null && m != null && d != null) {
        return _makeIsoDate(y, m, d);
      }
    }

    // Jan 25 2027
    final monDY =
        RegExp(r'([a-z]{3,9})[\s-]+(\d{1,2})[\s-]+(\d{2,4})').firstMatch(lower);
    if (monDY != null) {
      final m = _monthMap[monDY.group(1) ?? ''];
      final d = int.tryParse(monDY.group(2) ?? '');
      final y = int.tryParse(monDY.group(3) ?? '');
      if (y != null && m != null && d != null) {
        return _makeIsoDate(y, m, d);
      }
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
    final clean = _cleanTimeText(token);
    final hm = RegExp(r'^(\d{1,2})[:.](\d{2})\s*(am|pm)?$').firstMatch(clean);
    if (hm != null) {
      var h = int.tryParse(hm.group(1) ?? '');
      final m = int.tryParse(hm.group(2) ?? '');
      final suffix = hm.group(3);
      if (h == null || m == null || m < 0 || m > 59) return null;
      if (suffix == 'pm' && h < 12) h += 12;
      if (suffix == 'am' && h == 12) h = 0;
      if (h < 0 || h > 23) return null;
      return h * 60 + m;
    }

    final hOnly = RegExp(r'^(\d{1,2})\s*(am|pm)$').firstMatch(clean);
    if (hOnly != null) {
      var h = int.tryParse(hOnly.group(1) ?? '');
      final suffix = hOnly.group(2);
      if (h == null) return null;
      if (suffix == 'pm' && h < 12) h += 12;
      if (suffix == 'am' && h == 12) h = 0;
      if (h < 0 || h > 23) return null;
      return h * 60;
    }

    return null;
  }

  static String? _suffixOf(String token) {
    final clean = _cleanTimeText(token);
    if (clean.endsWith('am')) return 'am';
    if (clean.endsWith('pm')) return 'pm';
    return null;
  }

  static String _formatMinutes(int total) {
    var safe = total;
    if (safe < 0) safe = 0;
    if (safe > 23 * 60 + 59) safe = 23 * 60 + 59;
    final h = safe ~/ 60;
    final m = safe % 60;
    return '${h.toString().padLeft(2, '0')}:${m.toString().padLeft(2, '0')}';
  }

  static String? _normalizeTime(String raw) {
    final mins = _rawHourMinute(raw);
    if (mins == null) return null;
    return _formatMinutes(mins);
  }

  static _TimePair? _parseTimeRange(String raw) {
    final clean = _cleanTimeText(raw)
        .replaceAll(RegExp(r'\b(to|till|until)\b'), ' - ');
    if (clean.isEmpty) return null;

    final pieces = clean.split(RegExp(r'\s*[-–—]\s*'));
    if (pieces.length >= 2) {
      final startToken = pieces[0].trim();
      final endToken = pieces[1].trim();
      final startSuffix = _suffixOf(startToken);
      final endSuffix = _suffixOf(endToken);

      var startMin = _rawHourMinute(startToken);
      var endMin = _rawHourMinute(endToken);
      if (startMin == null) return null;
      if (endMin == null) return _TimePair(_formatMinutes(startMin), _formatMinutes(startMin + 60));

      // Propagate AM/PM when only the end time has a suffix (e.g., 1:45-3:45PM or 11:15-12:15PM)
      if (startSuffix == null && endSuffix == 'pm') {
        final startHour = startMin ~/ 60;
        if (startHour < 12) {
          final asPm = startMin + 12 * 60;
          if (asPm < endMin) {
            startMin = asPm;
          }
        }
      }

      // Afternoon wrap without suffixes (e.g., 12:15-01:15 -> 12:15-13:15)
      if (endMin <= startMin && endSuffix == null) {
        final endHour = endMin ~/ 60;
        if (endHour >= 1 && endHour <= 11) {
          endMin += 12 * 60;
        }
      }

      if (endMin <= startMin) {
        endMin = startMin + 60;
      }
      return _TimePair(_formatMinutes(startMin), _formatMinutes(endMin));
    }

    final single = _rawHourMinute(clean);
    if (single == null) return null;
    return _TimePair(_formatMinutes(single), _formatMinutes(single + 60));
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
        final startNorm = _normalizeTime(startRaw);
        final endNorm = _normalizeTime(endRaw);
        if (startNorm != null && endNorm != null) {
          final startRange = _parseTimeRange('$startNorm - $endNorm');
          if (startRange != null) return startRange;
        }
        return _parseTimeRange('$startRaw - $endRaw');
      }
      return _parseTimeRange(startRaw);
    }

    if (combinedRaw.isNotEmpty) {
      return _parseTimeRange(combinedRaw);
    }
    return null;
  }

  static bool _isValidSubjectName(String raw) {
    final clean = raw.trim().toLowerCase().replaceAll(RegExp(r'\s+'), ' ');
    if (_skipSubjectValues.contains(clean)) return false;
    if (clean.contains('tea break') ||
        clean.contains('lunch break') ||
        clean.contains('short break') ||
        clean == 'recess') {
      return false;
    }
    return true;
  }

  static String _readSubjectName(RawMap map) {
    final raw = (map['subject_name'] ??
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
    return raw;
  }

  static bool _isExamSectionKey(String rawKey) {
    final clean = rawKey.trim().toLowerCase().replaceAll('_', ' ');
    return RegExp(
      r'^(mse|ese|ut|ia|iat|tt|ca|mid\s*sem|mid\s*term|end\s*sem|unit\s*test|term\s*test|prelim|internal|external|exam|test|round)\s*[-–]?\s*(i|ii|iii|iv|1|2|3|4|a|b)?$',
    ).hasMatch(clean);
  }

  static bool _isWrapperKey(String rawKey) {
    final clean = rawKey.trim().toLowerCase().replaceAll(' ', '_');
    return _wrapperKeys.contains(clean);
  }

  static bool _isMetadataKey(String rawKey) {
    final clean = rawKey.trim().toLowerCase();
    return clean == 'type' ||
        clean == 'version' ||
        clean == 'exported_at' ||
        clean == 'college' ||
        clean == 'department' ||
        clean == 'semester' ||
        clean == 'sem' ||
        clean == 'year' ||
        clean == 'academic_year' ||
        clean == 'scheme' ||
        clean == 'division' ||
        clean == 'branch' ||
        clean == 'batch' ||
        clean == 'block' ||
        clean == 'room' ||
        clean == 'note' ||
        clean == 'notes' ||
        clean == 'w_e_f' ||
        clean == 'wef' ||
        clean == 'effective_from';
  }

  static bool _looksLikeGroupMap(RawMap map) {
    if (map.length < 2) return false;
    var candidateCount = 0;

    for (final entry in map.entries) {
      final key = entry.key.toString().trim();
      final val = entry.value;
      if (val is! Map && val is! List) continue;
      if (_isWrapperKey(key) ||
          _isMetadataKey(key) ||
          _isExamSectionKey(key) ||
          _normalizeDay(key) != null ||
          _normalizeDate(key) != null) {
        return false;
      }
      candidateCount++;
    }
    return candidateCount >= 2;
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

    // Extract inherited context from this map
    final rawDay = (node['day'] ??
            node['day_of_week'] ??
            node['weekday'] ??
            '')
        .toString();
    final dayHere = _normalizeDay(rawDay) ?? contextDay;

    final rawDate =
        (node['date'] ?? node['exam_date'] ?? node['day_date'] ?? '').toString();
    final dateHere = _normalizeDate(rawDate) ?? contextDate;

    final rawExamName = (node['exam_name'] ??
            node['exam_type'] ??
            node['round'] ??
            node['test_name'] ??
            '')
        .toString()
        .trim();
    final examNameHere = rawExamName.isNotEmpty ? rawExamName : contextExamName;

    final hasNestedCollection = node.values.any((v) => v is List || v is Map);
    final subjectRaw = _readSubjectName(node);

    // Leaf entry check: contains a subject name (and no nested list/map payload)
    if (!hasNestedCollection && subjectRaw.isNotEmpty) {
      if (!_isValidSubjectName(subjectRaw)) return;

      // Strip embedded bracketed time from subject name if present, e.g. "(10:00 am to 10:45 am)"
      var cleanSubject = subjectRaw;
      String? embeddedTime;
      final bracketMatch = RegExp(
        r'\(([^)]*\d{1,2}[:.]\d{2}[^)]*)\)',
      ).firstMatch(cleanSubject);
      if (bracketMatch != null) {
        embeddedTime = bracketMatch.group(1);
        cleanSubject = cleanSubject
            .replaceFirst(bracketMatch.group(0) ?? '', '')
            .trim();
      }
      if (!_isValidSubjectName(cleanSubject)) return;

      final timePair = (embeddedTime != null
              ? _parseTimeRange(embeddedTime)
              : null) ??
          _extractTimePair(node, contextTimeRange);

      if (dateHere.isNotEmpty) {
        final pair = timePair ?? const _TimePair('09:00', '10:00');
        out.examRows.add(
          ExamSeedRow(
            examName: examNameHere,
            date: dateHere,
            subjectName: cleanSubject,
            startTime: pair.start,
            endTime: pair.end,
          ),
        );
        return;
      }

      if (dayHere.isNotEmpty && timePair != null) {
        out.weeklySlots.add(
          TimetableSlot(
            dayOfWeek: dayHere,
            subjectCode: '',
            subjectName: cleanSubject,
            startTime: timePair.start,
            endTime: timePair.end,
            isExtra: false,
            isActive: true,
          ),
        );
        return;
      }
      return;
    }

    // Container object: propagate time string if present at this level
    final timeHere = (node['time'] ?? node['time_slot'] ?? node['timing'] ?? '')
        .toString()
        .trim();
    final nextTime = timeHere.isNotEmpty ? timeHere : contextTimeRange;

    for (final entry in node.entries) {
      final key = entry.key.toString().trim();
      final val = entry.value;
      if (val is! List && val is! Map) continue;

      final keyDay = _normalizeDay(key);
      final keyDate = _normalizeDate(key);
      final keyExam = _isExamSectionKey(key) ? key : '';
      final keyTime = _parseTimeRange(key) != null ? key : '';

      _collectEntries(
        val,
        out: out,
        contextDay: keyDay ?? dayHere,
        contextDate: keyDate ?? dateHere,
        contextExamName: keyExam.isNotEmpty ? keyExam : examNameHere,
        contextTimeRange: keyTime.isNotEmpty ? keyTime : nextTime,
      );
    }
  }

  static _CollectedEntries _dedupeAndSort(_CollectedEntries raw) {
    final clean = _CollectedEntries();

    final seenWeekly = <String>{};
    for (final slot in raw.weeklySlots) {
      final key =
          '${slot.dayOfWeek.toLowerCase()}|${slot.subjectName.trim().toLowerCase()}|${slot.startTime}|${slot.endTime}';
      if (seenWeekly.contains(key)) continue;
      seenWeekly.add(key);
      clean.weeklySlots.add(slot);
    }
    clean.weeklySlots.sort((a, b) {
      final dayA = _weekDays.indexOf(a.dayOfWeek);
      final dayB = _weekDays.indexOf(b.dayOfWeek);
      if (dayA != dayB) return dayA.compareTo(dayB);
      return a.startTime.compareTo(b.startTime);
    });

    final seenExams = <String>{};
    for (final exam in raw.examRows) {
      final key =
          '${exam.examName.trim().toLowerCase()}|${exam.date}|${exam.subjectName.trim().toLowerCase()}|${exam.startTime}|${exam.endTime}';
      if (seenExams.contains(key)) continue;
      seenExams.add(key);
      clean.examRows.add(exam);
    }
    clean.examRows.sort((a, b) {
      final d = a.date.compareTo(b.date);
      if (d != 0) return d;
      return a.startTime.compareTo(b.startTime);
    });

    return clean;
  }

  static ImportKind? _decideKind(
    String explicitType,
    _CollectedEntries entries,
  ) {
    if (explicitType == 'exam_timetable' && entries.examRows.isNotEmpty) {
      return ImportKind.examTimetable;
    }
    if (explicitType == 'weekly_timetable' && entries.weeklySlots.isNotEmpty) {
      return ImportKind.weeklyTimetable;
    }
    if (entries.examRows.isNotEmpty && entries.weeklySlots.isEmpty) {
      return ImportKind.examTimetable;
    }
    if (entries.weeklySlots.isNotEmpty && entries.examRows.isEmpty) {
      return ImportKind.weeklyTimetable;
    }
    if (entries.examRows.isNotEmpty || entries.weeklySlots.isNotEmpty) {
      return entries.examRows.length >= entries.weeklySlots.length
          ? ImportKind.examTimetable
          : ImportKind.weeklyTimetable;
    }
    return null;
  }

  static GroupOptionList _findMultiGroupOptions(
    RawMap map, {
    required String explicitType,
  }) {
    // Check direct level first
    if (_looksLikeGroupMap(map)) {
      final options = <ImportGroupOption>[];
      for (final entry in map.entries) {
        final key = entry.key.toString().trim();
        final val = entry.value;
        if (val is! Map && val is! List) continue;
        if (_isMetadataKey(key) || _isWrapperKey(key)) continue;

        final collected = _CollectedEntries();
        _collectEntries(val, out: collected);
        final cleaned = _dedupeAndSort(collected);
        if (cleaned.totalCount == 0) continue;

        final pickedKind = _decideKind(explicitType, cleaned);
        if (pickedKind == ImportKind.examTimetable) {
          options.add(
            ImportGroupOption(label: key, examRows: cleaned.examRows),
          );
        } else if (pickedKind == ImportKind.weeklyTimetable) {
          options.add(
            ImportGroupOption(label: key, weeklySlots: cleaned.weeklySlots),
          );
        }
      }
      if (options.length >= 2) return options;
    }

    // Otherwise check inside a single wrapper container (e.g., "data", "branches", "divisions")
    for (final entry in map.entries) {
      final key = entry.key.toString().trim();
      final val = entry.value;
      if (val is Map && _isWrapperKey(key)) {
        final nested = _findMultiGroupOptions(val, explicitType: explicitType);
        if (nested.length >= 2) return nested;
      }
    }

    return const [];
  }

  static ParsedImportResult parseJsonInput(String rawInput) {
    final trimmed = rawInput.trim();
    if (trimmed.isEmpty) {
      return const ParsedImportResult(
        errorMessage: 'Paste a JSON file first.',
      );
    }

    final decoded = _safeJsonDecode(trimmed);
    if (decoded == null) {
      return const ParsedImportResult(
        errorMessage:
            'Could not read JSON. Make sure you copied the FULL output from Gemini (from the first "{" to the last "}").',
      );
    }

    var explicitType = '';
    if (decoded is Map) {
      explicitType = (decoded['type'] ?? '').toString().trim().toLowerCase();

      // 1. Full Study Tracker Backup
      if (explicitType == 'study_tracker_backup' ||
          (decoded.containsKey('tables') && decoded['tables'] is Map)) {
        return _parseBackupObject(decoded);
      }

      // 2. Multi-branch / Multi-division JSON check (e.g., INFT / CMPN / Div-A / Div-D)
      final groupOptions =
          _findMultiGroupOptions(decoded, explicitType: explicitType);
      if (groupOptions.length >= 2) {
        final firstKind = groupOptions.first.examRows.isNotEmpty
            ? ImportKind.examTimetable
            : ImportKind.weeklyTimetable;
        return ParsedImportResult(
          kind: firstKind,
          groupOptions: groupOptions,
        );
      }
    }

    // 3. Universal recursive parser for ANY flat or nested weekly/exam timetable
    final rawEntries = _CollectedEntries();
    _collectEntries(decoded, out: rawEntries);
    final entries = _dedupeAndSort(rawEntries);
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
        weeklySlots: entries.weeklySlots,
      );
    }

    return const ParsedImportResult(
      errorMessage:
          'No valid lectures or exams found in this JSON. Use "Copy Prompt for Gemini" and paste the full output.',
    );
  }

  static ParsedImportResult _parseBackupObject(RawMap rawMap) {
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

  static int _listLength(dynamic raw) {
    return raw is List ? raw.length : 0;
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
