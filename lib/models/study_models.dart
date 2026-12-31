class TimetableSlot {
  final int? id;
  final String dayOfWeek; // 'Monday' .. 'Sunday'
  final String subjectCode;
  final String subjectName;
  final String startTime; // e.g., '09:00'
  final String endTime; // e.g., '10:00'
  final bool isExtra; // true = sudden one-off lecture, does not alter weekly timetable
  final String? extraDate; // 'YYYY-MM-DD' when isExtra == true

  const TimetableSlot({
    this.id,
    required this.dayOfWeek,
    required this.subjectCode,
    required this.subjectName,
    required this.startTime,
    required this.endTime,
    this.isExtra = false,
    this.extraDate,
  });

  Map<String, Object?> toMap() => <String, Object?>{
        'id': id,
        'day_of_week': dayOfWeek,
        'subject_code': subjectCode,
        'subject_name': subjectName,
        'start_time': startTime,
        'end_time': endTime,
        'is_extra': isExtra ? 1 : 0,
        'extra_date': extraDate,
      };

  factory TimetableSlot.fromMap(Map<String, Object?> map) => TimetableSlot(
        id: map['id'] as int?,
        dayOfWeek: map['day_of_week'] as String,
        subjectCode: map['subject_code'] as String,
        subjectName: map['subject_name'] as String,
        startTime: map['start_time'] as String,
        endTime: map['end_time'] as String,
        isExtra: (map['is_extra'] as int? ?? 0) == 1,
        extraDate: map['extra_date'] as String?,
      );
}

class AttendanceRecord {
  final int? id;
  final int slotId;
  final String date; // 'YYYY-MM-DD'
  final String status; // 'present' or 'absent'

  const AttendanceRecord({
    this.id,
    required this.slotId,
    required this.date,
    required this.status,
  });

  Map<String, Object?> toMap() => <String, Object?>{
        'id': id,
        'slot_id': slotId,
        'date': date,
        'status': status,
      };

  factory AttendanceRecord.fromMap(Map<String, Object?> map) => AttendanceRecord(
        id: map['id'] as int?,
        slotId: map['slot_id'] as int,
        date: map['date'] as String,
        status: map['status'] as String,
      );
}

class AttendanceSummary {
  final int attended;
  final int total;

  const AttendanceSummary({required this.attended, required this.total});

  double get percentage => total == 0 ? 0.0 : (attended / total) * 100.0;
}

class SyllabusItem {
  final int? id;
  final int semester;
  final String subjectCode;
  final String subjectName;
  final String moduleName;
  final String topicTitle;
  final bool isCompleted;
  final bool isPyq; // true = PYQ / question checklist item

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

  Map<String, Object?> toMap() => <String, Object?>{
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

  Map<String, Object?> toMap() => <String, Object?>{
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

  Map<String, Object?> toMap() => <String, Object?>{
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
