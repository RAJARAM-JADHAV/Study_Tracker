import 'dart:convert';

class TimetableSlot {
  final int? id;
  final String dayOfWeek; // 'Monday' .. 'Sunday'
  final String subjectCode; // optional, used mainly with Syllabus
  final String subjectName;
  final String startTime; // 'HH:mm' (24-hr for sorting)
  final String endTime; // 'HH:mm'
  final bool isExtra; // true = sudden one-off lecture
  final String? extraDate; // 'YYYY-MM-DD' when isExtra == true
  final bool isActive; // false = archived so past data stays safe

  const TimetableSlot({
    this.id,
    required this.dayOfWeek,
    this.subjectCode = '',
    required this.subjectName,
    required this.startTime,
    required this.endTime,
    this.isExtra = false,
    this.extraDate,
    this.isActive = true,
  });

  Map<String, Object?> toMap() => {
        'id': id,
        'day_of_week': dayOfWeek,
        'subject_code': subjectCode,
        'subject_name': subjectName,
        'start_time': startTime,
        'end_time': endTime,
        'is_extra': isExtra ? 1 : 0,
        'extra_date': extraDate,
        'is_active': isActive ? 1 : 0,
      };

  factory TimetableSlot.fromMap(Map<String, Object?> map) => TimetableSlot(
        id: map['id'] as int?,
        dayOfWeek: map['day_of_week'] as String,
        subjectCode: map['subject_code'] as String? ?? '',
        subjectName: map['subject_name'] as String,
        startTime: map['start_time'] as String,
        endTime: map['end_time'] as String,
        isExtra: (map['is_extra'] as int? ?? 0) == 1,
        extraDate: map['extra_date'] as String?,
        isActive: (map['is_active'] as int? ?? 1) == 1,
      );
}

class LectureOverride {
  final int slotId;
  final String date; // 'YYYY-MM-DD'
  final String subjectCode;
  final String subjectName;

  const LectureOverride({
    required this.slotId,
    required this.date,
    this.subjectCode = '',
    required this.subjectName,
  });

  Map<String, Object?> toMap() => {
        'slot_id': slotId,
        'date': date,
        'subject_code': subjectCode,
        'subject_name': subjectName,
      };

  factory LectureOverride.fromMap(Map<String, Object?> map) => LectureOverride(
        slotId: map['slot_id'] as int,
        date: map['date'] as String,
        subjectCode: map['subject_code'] as String? ?? '',
        subjectName: map['subject_name'] as String? ?? '',
      );
}

class AttendanceRecord {
  final int? id;
  final int slotId;
  final String date; // 'YYYY-MM-DD'
  final String status; // 'present' or 'absent'
  final String subjectCode; // snapshot preserved across timetable edits
  final String subjectName; // snapshot preserved across timetable edits
  final String startTime; // snapshot preserved across timetable edits
  final String endTime; // snapshot preserved across timetable edits

  const AttendanceRecord({
    this.id,
    required this.slotId,
    required this.date,
    required this.status,
    this.subjectCode = '',
    this.subjectName = '',
    this.startTime = '',
    this.endTime = '',
  });

  Map<String, Object?> toMap() => {
        'id': id,
        'slot_id': slotId,
        'date': date,
        'status': status,
        'subject_code': subjectCode,
        'subject_name': subjectName,
        'start_time': startTime,
        'end_time': endTime,
      };

  factory AttendanceRecord.fromMap(Map<String, Object?> map) => AttendanceRecord(
        id: map['id'] as int?,
        slotId: map['slot_id'] as int,
        date: map['date'] as String,
        status: map['status'] as String,
        subjectCode: map['subject_code'] as String? ?? '',
        subjectName: map['subject_name'] as String? ?? '',
        startTime: map['start_time'] as String? ?? '',
        endTime: map['end_time'] as String? ?? '',
      );
}

class AttendanceSummary {
  final int attended;
  final int total;

  const AttendanceSummary({required this.attended, required this.total});

  double get percentage => total == 0 ? 0.0 : (attended / total) * 100.0;

  int get neededFor75 {
    if (total == 0 || attended * 4 >= total * 3) return 0;
    return (total * 3) - (attended * 4);
  }

  int get canSkipAt75 {
    if (total == 0 || attended * 4 < total * 3) return 0;
    return ((attended * 4) - (total * 3)) ~/ 3;
  }
}

class SubjectAttendanceStat {
  final String subjectCode;
  final String subjectName;
  final int attended;
  final int total;

  const SubjectAttendanceStat({
    this.subjectCode = '',
    required this.subjectName,
    required this.attended,
    required this.total,
  });

  double get percentage => total == 0 ? 0.0 : (attended / total) * 100.0;

  int get neededFor75 {
    if (total == 0 || attended * 4 >= total * 3) return 0;
    return (total * 3) - (attended * 4);
  }

  int get canSkipAt75 {
    if (total == 0 || attended * 4 < total * 3) return 0;
    return ((attended * 4) - (total * 3)) ~/ 3;
  }

  Map<String, Object?> toJsonMap() => {
        'subject_code': subjectCode,
        'subject_name': subjectName,
        'attended': attended,
        'total': total,
      };

  factory SubjectAttendanceStat.fromJsonMap(Map<String, dynamic> map) =>
      SubjectAttendanceStat(
        subjectCode: map['subject_code'] as String? ?? '',
        subjectName: map['subject_name'] as String? ?? 'Unknown Subject',
        attended: (map['attended'] as num? ?? 0).toInt(),
        total: (map['total'] as num? ?? 0).toInt(),
      );
}

class MonthlyReport {
  final String yearMonth; // 'YYYY-MM'
  final int attended;
  final int total;
  final int holidayDays;
  final int examDays;
  final int absentDays;
  final List<SubjectAttendanceStat> subjects;
  final String updatedAt;

  const MonthlyReport({
    required this.yearMonth,
    required this.attended,
    required this.total,
    required this.holidayDays,
    required this.examDays,
    required this.absentDays,
    required this.subjects,
    required this.updatedAt,
  });

  double get percentage => total == 0 ? 0.0 : (attended / total) * 100.0;

  int get neededFor75 {
    if (total == 0 || attended * 4 >= total * 3) return 0;
    return (total * 3) - (attended * 4);
  }

  int get canSkipAt75 {
    if (total == 0 || attended * 4 < total * 3) return 0;
    return ((attended * 4) - (total * 3)) ~/ 3;
  }

  Map<String, Object?> toMap() => {
        'year_month': yearMonth,
        'attended': attended,
        'total': total,
        'holiday_days': holidayDays,
        'exam_days': examDays,
        'absent_days': absentDays,
        'subject_breakdown_json': jsonEncode(
          subjects.map((s) => s.toJsonMap()).toList(),
        ),
        'updated_at': updatedAt,
      };

  factory MonthlyReport.fromMap(Map<String, Object?> map) {
    final List<SubjectAttendanceStat> parsedSubjects = [];
    final rawJson = map['subject_breakdown_json'] as String? ?? '[]';
    try {
      final decoded = jsonDecode(rawJson) as List<dynamic>;
      for (final item in decoded) {
        if (item is Map<String, dynamic>) {
          parsedSubjects.add(SubjectAttendanceStat.fromJsonMap(item));
        }
      }
    } catch (_) {
      // Keep empty list if JSON is malformed.
    }

    return MonthlyReport(
      yearMonth: map['year_month'] as String? ?? '',
      attended: map['attended'] as int? ?? 0,
      total: map['total'] as int? ?? 0,
      holidayDays: map['holiday_days'] as int? ?? 0,
      examDays: map['exam_days'] as int? ?? 0,
      absentDays: map['absent_days'] as int? ?? 0,
      subjects: parsedSubjects,
      updatedAt: map['updated_at'] as String? ?? '',
    );
  }
}

class SyllabusItem {
  final int? id;
  final int semester;
  final String subjectCode;
  final String subjectName;
  final String moduleName;
  final String topicTitle;
  final bool isCompleted;
  final bool isPyq;

  const SyllabusItem({
    this.id,
    required this.semester,
    required this.subjectCode,
    required this.subjectName,
    required this.moduleName,
    required this.topicTitle,
    this.isCompleted = false,
    this.isPyq = false,
  });

  Map<String, Object?> toMap() => {
        'id': id,
        'semester': semester,
        'subject_code': subjectCode,
        'subject_name': subjectName,
        'module_name': moduleName,
        'topic_title': topicTitle,
        'is_completed': isCompleted ? 1 : 0,
        'is_pyq': isPyq ? 1 : 0,
      };

  factory SyllabusItem.fromMap(Map<String, Object?> map) => SyllabusItem(
        id: map['id'] as int?,
        semester: map['semester'] as int,
        subjectCode: map['subject_code'] as String,
        subjectName: map['subject_name'] as String,
        moduleName: map['module_name'] as String,
        topicTitle: map['topic_title'] as String,
        isCompleted: (map['is_completed'] as int? ?? 0) == 1,
        isPyq: (map['is_pyq'] as int? ?? 0) == 1,
      );
}

class TaskItem {
  final int? id;
  final String title;
  final String type; // 'task' or 'assignment'
  final String? subjectCode;
  final String date; // 'YYYY-MM-DD'
  final String? startTime;
  final String? endTime;
  final String status; // 'process' or 'done'

  const TaskItem({
    this.id,
    required this.title,
    required this.type,
    this.subjectCode,
    required this.date,
    this.startTime,
    this.endTime,
    this.status = 'process',
  });

  Map<String, Object?> toMap() => {
        'id': id,
        'title': title,
        'type': type,
        'subject_code': subjectCode,
        'date': date,
        'start_time': startTime,
        'end_time': endTime,
        'status': status,
      };

  factory TaskItem.fromMap(Map<String, Object?> map) => TaskItem(
        id: map['id'] as int?,
        title: map['title'] as String,
        type: map['type'] as String,
        subjectCode: map['subject_code'] as String?,
        date: map['date'] as String,
        startTime: map['start_time'] as String?,
        endTime: map['end_time'] as String?,
        status: map['status'] as String? ?? 'process',
      );
}

class FocusSession {
  final int? id;
  final String date; // 'YYYY-MM-DD'
  final int durationSeconds;
  final String mode; // 'stopwatch' or 'timer'

  const FocusSession({
    this.id,
    required this.date,
    required this.durationSeconds,
    required this.mode,
  });

  Map<String, Object?> toMap() => {
        'id': id,
        'date': date,
        'duration_seconds': durationSeconds,
        'mode': mode,
      };

  factory FocusSession.fromMap(Map<String, Object?> map) => FocusSession(
        id: map['id'] as int?,
        date: map['date'] as String,
        durationSeconds: map['duration_seconds'] as int,
        mode: map['mode'] as String,
      );
}
