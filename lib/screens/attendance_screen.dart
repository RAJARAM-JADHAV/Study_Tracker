import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../db/database_helper.dart';
import '../models/study_models.dart';
import '../widgets/circular_gauge.dart';
import 'monthly_reports_screen.dart';

const List<String> _kWeekDays = [
  'Monday',
  'Tuesday',
  'Wednesday',
  'Thursday',
  'Friday',
  'Saturday',
  'Sunday',
];

const List<String> _kShortDays = [
  'Mon',
  'Tue',
  'Wed',
  'Thu',
  'Fri',
  'Sat',
  'Sun',
];

String _formatDisplayTime(String hhmm) {
  final parts = hhmm.split(':');
  if (parts.length != 2) return hhmm;
  final hour = int.tryParse(parts[0]);
  final minute = int.tryParse(parts[1]);
  if (hour == null || minute == null) return hhmm;
  final suffix = hour >= 12 ? 'PM' : 'AM';
  final displayHour = hour % 12 == 0 ? 12 : hour % 12;
  final minStr = minute.toString().padLeft(2, '0');
  return '$displayHour:$minStr $suffix';
}

class AttendanceScreen extends StatefulWidget {
  final VoidCallback onOpenSettings;

  const AttendanceScreen({super.key, required this.onOpenSettings});

  @override
  State<AttendanceScreen> createState() => _AttendanceScreenState();
}

class _AttendanceScreenState extends State<AttendanceScreen> {
  late final DateTime _today;
  late final String _todayIso;
  late final String _todayMonth;
  late final String _todayWeekday;

  List<TimetableSlot> _todaySlots = [];
  SlotStatusMap _statusMap = {};
  String? _dayStatus; // 'holiday', 'exam', 'absent_day', or null

  AttendanceSummary _monthlySummary =
      const AttendanceSummary(attended: 0, total: 0);
  AttendanceSummary _overallSummary =
      const AttendanceSummary(attended: 0, total: 0);
  List<SubjectAttendanceStat> _monthlySubjects = [];
  List<SubjectAttendanceStat> _overallSubjects = [];

  bool _showMonthlyStats = true;
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    _today = DateTime.now();
    _todayIso = DateFormat('yyyy-MM-dd').format(_today);
    _todayMonth = DateFormat('yyyy-MM').format(_today);
    _todayWeekday = _kWeekDays[_today.weekday - 1];
    _loadData();
  }

  Future<void> _loadData() async {
    final db = DatabaseHelper.instance;
    final slots = await db.getSlotsForDate(
      date: _todayIso,
      dayOfWeek: _todayWeekday,
    );
    final statusMap = await db.getAttendanceMapForDate(_todayIso);
    final dayStatus = await db.getDayStatus(_todayIso);
    final monthly = await db.getMonthlyAttendance(_todayMonth);
    final overall = await db.getOverallAttendance();
    final monthlySubs = await db.getSubjectStats(yearMonth: _todayMonth);
    final overallSubs = await db.getSubjectStats();

    if (!mounted) return;
    setState(() {
      _todaySlots = slots;
      _statusMap = statusMap;
      _dayStatus = dayStatus;
      _monthlySummary = monthly;
      _overallSummary = overall;
      _monthlySubjects = monthlySubs;
      _overallSubjects = overallSubs;
      _loading = false;
    });
  }

  Future<void> _handleDayModeTap(String targetStatus) async {
    final db = DatabaseHelper.instance;

    // Tapping the already-active mode toggles / cancels it
    if (_dayStatus == targetStatus) {
      await db.setDayStatus(
        date: _todayIso,
        dayOfWeek: _todayWeekday,
        status: null,
        clearAttendance: targetStatus == 'absent_day',
      );
      await _loadData();
      if (!mounted) return;
      _showToast(
        targetStatus == 'absent_day'
            ? 'Whole-day Absent cleared'
            : (targetStatus == 'exam'
                ? 'Exam Day canceled'
                : 'Holiday canceled'),
      );
      return;
    }

    // Confirm only if switching to Holiday/Exam would clear already-marked lectures
    if ((targetStatus == 'holiday' || targetStatus == 'exam') &&
        _statusMap.isNotEmpty) {
      final modeLabel = targetStatus == 'holiday' ? 'Holiday' : 'Exam Day';
      final confirmed = await showDialog<bool>(
        context: context,
        builder: (dialogContext) => AlertDialog(
          title: Text('Mark today as $modeLabel?'),
          content: Text(
            'This clears ${_statusMap.length} marked lecture(s) for today so today is not counted in your attendance %.',
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(dialogContext, false),
              child: const Text('Cancel'),
            ),
            FilledButton(
              onPressed: () => Navigator.pop(dialogContext, true),
              child: const Text('Confirm'),
            ),
          ],
        ),
      );
      if (confirmed != true) return;
    }

    await db.setDayStatus(
      date: _todayIso,
      dayOfWeek: _todayWeekday,
      status: targetStatus,
    );
    await _loadData();

    if (!mounted) return;
    if (targetStatus == 'holiday') {
      _showToast('Marked as Holiday (not counted in %)');
    } else if (targetStatus == 'exam') {
      _showToast('Marked as Exam Day — best of luck!');
    } else {
      _showToast(
        _todaySlots.isEmpty
            ? 'Whole day marked Absent. Add lectures to include in %.'
            : 'All ${_todaySlots.length} lecture(s) marked Absent',
      );
    }
  }

  Future<void> _markAllAbsentQuick() async {
    if (_dayStatus == 'holiday' || _dayStatus == 'exam') return;
    if (_todaySlots.isEmpty) {
      _showToast('No lectures scheduled for today yet.');
      return;
    }
    await DatabaseHelper.instance.markAllSlotsAbsent(
      date: _todayIso,
      dayOfWeek: _todayWeekday,
      setWholeDayFlag: false,
    );
    await _loadData();
    if (!mounted) return;
    _showToast('All lectures set to Absent (tap any card to change)');
  }

  Future<void> _markSlot(TimetableSlot slot, String status) async {
    final slotId = slot.id;
    if (slotId == null) return;
    // Anti-spam: tapping the already-selected choice does nothing
    if (_statusMap[slotId] == status) return;
    if (_dayStatus == 'holiday' || _dayStatus == 'exam') return;

    await DatabaseHelper.instance.markAttendance(
      slotId: slotId,
      date: _todayIso,
      status: status,
      subjectCode: slot.subjectCode,
      subjectName: slot.subjectName,
      startTime: slot.startTime,
      endTime: slot.endTime,
    );
    await _loadData();
  }

  Future<void> _deleteExtraLecture(TimetableSlot slot) async {
    final slotId = slot.id;
    if (slotId == null) return;
    await DatabaseHelper.instance.deleteExtraSlot(
      slotId: slotId,
      date: _todayIso,
    );
    await _loadData();
    if (!mounted) return;
    _showToast('Extra lecture removed');
  }

  Future<void> _openAddExtraLecture() async {
    final knownSubjects = await DatabaseHelper.instance.getKnownSubjects();
    if (!mounted) return;

    final saved = await showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      builder: (_) => _LectureFormSheet(
        title: 'Add Extra Lecture (Today Only)',
        subtitle:
            'Adds a sudden class for $_todayWeekday without changing your regular weekly timetable.',
        fixedDay: _todayWeekday,
        isExtra: true,
        extraDate: _todayIso,
        knownSubjects: knownSubjects,
      ),
    );
    if (saved == true) {
      await _loadData();
      if (!mounted) return;
      _showToast('Extra lecture added for today');
    }
  }

  Future<void> _openTimetableManager() async {
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      builder: (_) => _TimetableManagerSheet(
        initialDayIndex: _today.weekday - 1,
      ),
    );
    await _loadData();
  }

  void _openMonthlyReports() {
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => const MonthlyReportsScreen(),
      ),
    );
  }

  void _showToast(String message) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(message),
        behavior: SnackBarBehavior.floating,
        duration: const Duration(seconds: 2),
      ),
    );
  }

  bool get _isNoLectureDay => _dayStatus == 'holiday' || _dayStatus == 'exam';

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final activeSubjects =
        _showMonthlyStats ? _monthlySubjects : _overallSubjects;

    return Scaffold(
      appBar: AppBar(
        title: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(
              'Attendance',
              style: TextStyle(fontWeight: FontWeight.w700),
            ),
            Text(
              DateFormat('EEEE, d MMM yyyy').format(_today),
              style: theme.textTheme.bodySmall?.copyWith(
                color: theme.colorScheme.onSurfaceVariant,
              ),
            ),
          ],
        ),
        actions: [
          IconButton(
            tooltip: 'Monthly Reports',
            onPressed: _openMonthlyReports,
            icon: const Icon(Icons.bar_chart_rounded),
          ),
          IconButton(
            tooltip: 'Manage Timetable',
            onPressed: _openTimetableManager,
            icon: const Icon(Icons.edit_calendar_outlined),
          ),
          IconButton(
            tooltip: 'Settings',
            onPressed: widget.onOpenSettings,
            icon: const Icon(Icons.settings_outlined),
          ),
        ],
      ),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : RefreshIndicator(
              onRefresh: _loadData,
              child: ListView(
                padding: const EdgeInsets.fromLTRB(16, 8, 16, 28),
                children: [
                  // Quick Monthly / Overall Summary Bar
                  Card(
                    child: Padding(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 16,
                        vertical: 14,
                      ),
                      child: Row(
                        children: [
                          CircularGauge(
                            percentage: _monthlySummary.percentage,
                            size: 60,
                            strokeWidth: 6,
                            label: 'Month',
                          ),
                          const SizedBox(width: 14),
                          CircularGauge(
                            percentage: _overallSummary.percentage,
                            size: 60,
                            strokeWidth: 6,
                            label: 'Overall',
                          ),
                          const SizedBox(width: 14),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  _monthlySummary.total == 0
                                      ? 'Fresh Start!'
                                      : (_monthlySummary.percentage >= 75
                                          ? 'Safe Zone (>= 75%)'
                                          : 'Below 75% Target'),
                                  style: theme.textTheme.labelLarge?.copyWith(
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                                const SizedBox(height: 3),
                                Text(
                                  _monthlySummary.total == 0
                                      ? 'Tap lectures below to log today.'
                                      : (_monthlySummary.percentage >= 75
                                          ? 'Safe to skip ${_monthlySummary.canSkipAt75} lecture(s).'
                                          : 'Attend next ${_monthlySummary.neededFor75} for 75%.'),
                                  style: theme.textTheme.bodySmall?.copyWith(
                                    color: theme.colorScheme.onSurfaceVariant,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(height: 12),

                  // Day Mode Strip: Holiday | Exam Day | Absent All
                  Row(
                    children: [
                      Expanded(
                        child: _DayModeButton(
                          icon: Icons.beach_access_rounded,
                          label: 'Holiday',
                          color: const Color(0xFF0284C7),
                          selected: _dayStatus == 'holiday',
                          onTap: () => _handleDayModeTap('holiday'),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: _DayModeButton(
                          icon: Icons.quiz_outlined,
                          label: 'Exam Day',
                          color: const Color(0xFF7C3AED),
                          selected: _dayStatus == 'exam',
                          onTap: () => _handleDayModeTap('exam'),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: _DayModeButton(
                          icon: Icons.event_busy_rounded,
                          label: 'Absent All',
                          color: const Color(0xFFDC2626),
                          selected: _dayStatus == 'absent_day',
                          onTap: () => _handleDayModeTap('absent_day'),
                        ),
                      ),
                    ],
                  ),

                  // Animated Banner when Holiday / Exam / Absent All is active
                  AnimatedSize(
                    duration: const Duration(milliseconds: 240),
                    curve: Curves.easeOutCubic,
                    child: _dayStatus == null
                        ? const SizedBox.shrink()
                        : Padding(
                            padding: const EdgeInsets.only(top: 10),
                            child: _DayStatusBanner(
                              status: _dayStatus!,
                              onUndo: () => _handleDayModeTap(_dayStatus!),
                            ),
                          ),
                  ),
                  const SizedBox(height: 16),

                  // Today's Lectures Header + 2nd Absent-All trigger + Extra Lecture button
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          '$_todayWeekday\'s Lectures (${_todaySlots.length})',
                          style: theme.textTheme.titleSmall?.copyWith(
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                      if (!_isNoLectureDay && _todaySlots.isNotEmpty)
                        TextButton.icon(
                          style: TextButton.styleFrom(
                            visualDensity: VisualDensity.compact,
                            foregroundColor: const Color(0xFFDC2626),
                          ),
                          onPressed: _markAllAbsentQuick,
                          icon: const Icon(Icons.close_rounded, size: 16),
                          label: const Text('All Absent'),
                        ),
                      const SizedBox(width: 4),
                      FilledButton.tonalIcon(
                        style: FilledButton.styleFrom(
                          visualDensity: VisualDensity.compact,
                          padding: const EdgeInsets.symmetric(horizontal: 10),
                        ),
                        onPressed:
                            _isNoLectureDay ? null : _openAddExtraLecture,
                        icon: const Icon(Icons.add_rounded, size: 16),
                        label: const Text('Extra'),
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),

                  // Today's Lecture Cards (or Empty State)
                  if (_todaySlots.isEmpty)
                    Card(
                      child: Padding(
                        padding: const EdgeInsets.all(20),
                        child: Column(
                          children: [
                            Icon(
                              Icons.edit_calendar_outlined,
                              size: 40,
                              color: theme.colorScheme.primary,
                            ),
                            const SizedBox(height: 10),
                            Text(
                              'No lectures scheduled for $_todayWeekday',
                              style: theme.textTheme.titleSmall?.copyWith(
                                fontWeight: FontWeight.w700,
                              ),
                              textAlign: TextAlign.center,
                            ),
                            const SizedBox(height: 4),
                            Text(
                              'Add your weekly timetable once, or tap Extra for a sudden lecture.',
                              style: theme.textTheme.bodySmall?.copyWith(
                                color: theme.colorScheme.onSurfaceVariant,
                              ),
                              textAlign: TextAlign.center,
                            ),
                            const SizedBox(height: 14),
                            FilledButton.icon(
                              onPressed: _openTimetableManager,
                              icon: const Icon(Icons.add_rounded),
                              label: const Text('Set Up Weekly Timetable'),
                            ),
                          ],
                        ),
                      ),
                    )
                  else
                    AnimatedOpacity(
                      duration: const Duration(milliseconds: 240),
                      opacity: _isNoLectureDay ? 0.45 : 1.0,
                      child: IgnorePointer(
                        ignoring: _isNoLectureDay,
                        child: Column(
                          children: _todaySlots.map((slot) {
                            final status =
                                slot.id == null ? null : _statusMap[slot.id!];
                            return _LectureCard(
                              slot: slot,
                              selectedStatus: status,
                              onMarkPresent: () => _markSlot(slot, 'present'),
                              onMarkAbsent: () => _markSlot(slot, 'absent'),
                              onDeleteExtra: slot.isExtra
                                  ? () => _deleteExtraLecture(slot)
                                  : null,
                            );
                          }).toList(),
                        ),
                      ),
                    ),
                  const SizedBox(height: 20),

                  // Per-Subject Attendance Section (Monthly / Overall)
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          'Subject-wise Attendance',
                          style: theme.textTheme.titleSmall?.copyWith(
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                      ChoiceChip(
                        label: const Text('Month'),
                        selected: _showMonthlyStats,
                        visualDensity: VisualDensity.compact,
                        onSelected: (_) {
                          setState(() {
                            _showMonthlyStats = true;
                          });
                        },
                      ),
                      const SizedBox(width: 6),
                      ChoiceChip(
                        label: const Text('Overall'),
                        selected: !_showMonthlyStats,
                        visualDensity: VisualDensity.compact,
                        onSelected: (_) {
                          setState(() {
                            _showMonthlyStats = false;
                          });
                        },
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),

                  AnimatedSwitcher(
                    duration: const Duration(milliseconds: 250),
                    child: activeSubjects.isEmpty
                        ? Card(
                            key: const ValueKey<String>('empty_subs'),
                            child: Padding(
                              padding: const EdgeInsets.all(16),
                              child: Text(
                                'Once you mark Present or Absent, each subject\'s circular gauge will appear here.',
                                style: theme.textTheme.bodySmall?.copyWith(
                                  color: theme.colorScheme.onSurfaceVariant,
                                ),
                              ),
                            ),
                          )
                        : Column(
                            key: ValueKey<String>(
                              _showMonthlyStats ? 'sub_month' : 'sub_overall',
                            ),
                            children: activeSubjects.map((stat) {
                              return Card(
                                margin: const EdgeInsets.only(bottom: 10),
                                child: Padding(
                                  padding: const EdgeInsets.all(14),
                                  child: Row(
                                    children: [
                                      CircularGauge(
                                        percentage: stat.percentage,
                                        size: 56,
                                        strokeWidth: 6,
                                      ),
                                      const SizedBox(width: 14),
                                      Expanded(
                                        child: Column(
                                          crossAxisAlignment:
                                              CrossAxisAlignment.start,
                                          children: [
                                            Text(
                                              stat.subjectName,
                                              maxLines: 1,
                                              overflow: TextOverflow.ellipsis,
                                              style: theme.textTheme.titleSmall
                                                  ?.copyWith(
                                                fontWeight: FontWeight.w700,
                                              ),
                                            ),
                                            const SizedBox(height: 2),
                                            Text(
                                              '${stat.subjectCode} • ${stat.attended}/${stat.total} lectures',
                                              style: theme.textTheme.bodySmall
                                                  ?.copyWith(
                                                color: theme.colorScheme
                                                    .onSurfaceVariant,
                                              ),
                                            ),
                                            const SizedBox(height: 2),
                                            Text(
                                              stat.percentage >= 75
                                                  ? 'Safe to skip ${stat.canSkipAt75} lecture(s)'
                                                  : 'Attend next ${stat.neededFor75} for 75%',
                                              style: theme.textTheme.labelSmall
                                                  ?.copyWith(
                                                color: stat.percentage >= 75
                                                    ? const Color(0xFF16A34A)
                                                    : const Color(0xFFDC2626),
                                                fontWeight: FontWeight.w600,
                                              ),
                                            ),
                                          ],
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              );
                            }).toList(),
                          ),
                  ),
                  const SizedBox(height: 12),

                  // Stored Monthly Reports Card
                  Card(
                    clipBehavior: Clip.antiAlias,
                    child: InkWell(
                      onTap: _openMonthlyReports,
                      child: Padding(
                        padding: const EdgeInsets.all(16),
                        child: Row(
                          children: [
                            Container(
                              padding: const EdgeInsets.all(10),
                              decoration: BoxDecoration(
                                color: theme.colorScheme.primaryContainer,
                                borderRadius: BorderRadius.circular(14),
                              ),
                              child: Icon(
                                Icons.history_rounded,
                                color: theme.colorScheme.onPrimaryContainer,
                              ),
                            ),
                            const SizedBox(width: 14),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    'View Monthly Reports',
                                    style: theme.textTheme.titleSmall?.copyWith(
                                      fontWeight: FontWeight.w700,
                                    ),
                                  ),
                                  const SizedBox(height: 2),
                                  Text(
                                    'Saved summaries for every month, safe even if you change your timetable.',
                                    style: theme.textTheme.bodySmall?.copyWith(
                                      color: theme.colorScheme.onSurfaceVariant,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            const Icon(Icons.chevron_right_rounded),
                          ],
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
    );
  }
}

class _DayModeButton extends StatelessWidget {
  final IconData icon;
  final String label;
  final Color color;
  final bool selected;
  final VoidCallback onTap;

  const _DayModeButton({
    required this.icon,
    required this.label,
    required this.color,
    required this.selected,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return AnimatedContainer(
      duration: const Duration(milliseconds: 220),
      curve: Curves.easeOutCubic,
      decoration: BoxDecoration(
        color: selected
            ? color.withOpacity(0.16)
            : theme.cardTheme.color ?? theme.colorScheme.surface,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(
          color: selected
              ? color
              : theme.colorScheme.outlineVariant.withOpacity(0.5),
          width: selected ? 1.6 : 1.0,
        ),
      ),
      child: InkWell(
        borderRadius: BorderRadius.circular(16),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 11, horizontal: 6),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(
                icon,
                size: 20,
                color: selected ? color : theme.colorScheme.onSurfaceVariant,
              ),
              const SizedBox(height: 4),
              Text(
                label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w700,
                  color: selected ? color : theme.colorScheme.onSurface,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _DayStatusBanner extends StatelessWidget {
  final String status;
  final VoidCallback onUndo;

  const _DayStatusBanner({required this.status, required this.onUndo});

  @override
  Widget build(BuildContext context) {
    final Color color;
    final IconData icon;
    final String text;

    if (status == 'holiday') {
      color = const Color(0xFF0284C7);
      icon = Icons.beach_access_rounded;
      text = 'Holiday — today\'s lectures are skipped and not counted in %.';
    } else if (status == 'exam') {
      color = const Color(0xFF7C3AED);
      icon = Icons.quiz_outlined;
      text = 'Exam Day — no regular lectures counted. Best of luck!';
    } else {
      color = const Color(0xFFDC2626);
      icon = Icons.event_busy_rounded;
      text = 'Whole day marked Absent. Tap any lecture to switch to Present.';
    }

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
      decoration: BoxDecoration(
        color: color.withOpacity(0.12),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: color.withOpacity(0.4)),
      ),
      child: Row(
        children: [
          Icon(icon, color: color, size: 20),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              text,
              style: TextStyle(
                color: color,
                fontSize: 12.5,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
          TextButton.icon(
            style: TextButton.styleFrom(
              foregroundColor: color,
              visualDensity: VisualDensity.compact,
            ),
            onPressed: onUndo,
            icon: const Icon(Icons.undo_rounded, size: 16),
            label: const Text('Undo'),
          ),
        ],
      ),
    );
  }
}

class _LectureCard extends StatelessWidget {
  final TimetableSlot slot;
  final String? selectedStatus;
  final VoidCallback onMarkPresent;
  final VoidCallback onMarkAbsent;
  final VoidCallback? onDeleteExtra;

  const _LectureCard({
    required this.slot,
    required this.selectedStatus,
    required this.onMarkPresent,
    required this.onMarkAbsent,
    this.onDeleteExtra,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isPresent = selectedStatus == 'present';
    final isAbsent = selectedStatus == 'absent';

    return Card(
      margin: const EdgeInsets.only(bottom: 10),
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Icon(
                  Icons.schedule_rounded,
                  size: 14,
                  color: theme.colorScheme.onSurfaceVariant,
                ),
                const SizedBox(width: 4),
                Text(
                  '${_formatDisplayTime(slot.startTime)} – ${_formatDisplayTime(slot.endTime)}',
                  style: theme.textTheme.labelSmall?.copyWith(
                    color: theme.colorScheme.onSurfaceVariant,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                const SizedBox(width: 8),
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 7,
                    vertical: 2,
                  ),
                  decoration: BoxDecoration(
                    color: theme.colorScheme.primaryContainer.withOpacity(0.7),
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: Text(
                    slot.subjectCode,
                    style: theme.textTheme.labelSmall?.copyWith(
                      fontWeight: FontWeight.w700,
                      color: theme.colorScheme.onPrimaryContainer,
                    ),
                  ),
                ),
                if (slot.isExtra) ...[
                  const SizedBox(width: 6),
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 7,
                      vertical: 2,
                    ),
                    decoration: BoxDecoration(
                      color: const Color(0xFFF59E0B).withOpacity(0.18),
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: const Text(
                      'EXTRA',
                      style: TextStyle(
                        fontSize: 10,
                        fontWeight: FontWeight.w700,
                        color: Color(0xFFD97706),
                      ),
                    ),
                  ),
                ],
                const Spacer(),
                if (onDeleteExtra != null)
                  IconButton(
                    tooltip: 'Remove extra lecture',
                    visualDensity: VisualDensity.compact,
                    onPressed: onDeleteExtra,
                    icon: const Icon(Icons.delete_outline_rounded, size: 18),
                  ),
              ],
            ),
            const SizedBox(height: 6),
            Text(
              slot.subjectName,
              style: theme.textTheme.titleSmall?.copyWith(
                fontWeight: FontWeight.w700,
              ),
            ),
            const SizedBox(height: 10),
            Row(
              children: [
                Expanded(
                  child: _SingleChoiceToggle(
                    icon: Icons.check_circle_rounded,
                    label: 'Present',
                    activeColor: const Color(0xFF16A34A),
                    selected: isPresent,
                    onTap: onMarkPresent,
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: _SingleChoiceToggle(
                    icon: Icons.cancel_rounded,
                    label: 'Absent',
                    activeColor: const Color(0xFFDC2626),
                    selected: isAbsent,
                    onTap: onMarkAbsent,
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _SingleChoiceToggle extends StatelessWidget {
  final IconData icon;
  final String label;
  final Color activeColor;
  final bool selected;
  final VoidCallback onTap;

  const _SingleChoiceToggle({
    required this.icon,
    required this.label,
    required this.activeColor,
    required this.selected,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return AnimatedContainer(
      duration: const Duration(milliseconds: 180),
      decoration: BoxDecoration(
        color: selected
            ? activeColor
            : activeColor.withOpacity(0.08),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(
          color: selected
              ? activeColor
              : theme.colorScheme.outlineVariant.withOpacity(0.45),
        ),
      ),
      child: InkWell(
        borderRadius: BorderRadius.circular(12),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 9),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(
                icon,
                size: 18,
                color: selected ? Colors.white : activeColor,
              ),
              const SizedBox(width: 6),
              Text(
                label,
                style: TextStyle(
                  fontWeight: FontWeight.w700,
                  fontSize: 13,
                  color: selected ? Colors.white : activeColor,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

// ---- Non-Destructive Timetable Manager Sheet ----
class _TimetableManagerSheet extends StatefulWidget {
  final int initialDayIndex;

  const _TimetableManagerSheet({required this.initialDayIndex});

  @override
  State<_TimetableManagerSheet> createState() => _TimetableManagerSheetState();
}

class _TimetableManagerSheetState extends State<_TimetableManagerSheet> {
  late int _dayIndex;
  List<TimetableSlot> _daySlots = [];
  List<SubjectAttendanceStat> _knownSubjects = [];
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    _dayIndex = widget.initialDayIndex;
    _loadDay();
  }

  String get _selectedDay => _kWeekDays[_dayIndex];

  Future<void> _loadDay() async {
    final db = DatabaseHelper.instance;
    final slots = await db.getRegularSlotsForDay(_selectedDay);
    final subs = await db.getKnownSubjects();
    if (!mounted) return;
    setState(() {
      _daySlots = slots;
      _knownSubjects = subs;
      _loading = false;
    });
  }

  Future<void> _openAddLecture() async {
    final saved = await showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      builder: (_) => _LectureFormSheet(
        title: 'Add Lecture ($_selectedDay)',
        subtitle: 'Pick an existing subject chip or add a new subject.',
        fixedDay: _selectedDay,
        isExtra: false,
        knownSubjects: _knownSubjects,
      ),
    );
    if (saved == true) {
      await _loadDay();
    }
  }

  Future<void> _openEditSlot(TimetableSlot slot) async {
    final saved = await showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      builder: (_) => _LectureFormSheet(
        title: 'Update Lecture ($_selectedDay)',
        subtitle:
            'Replaces this weekly slot safely — past attendance keeps its original subject & time.',
        fixedDay: _selectedDay,
        isExtra: false,
        replacingSlot: slot,
        knownSubjects: _knownSubjects,
      ),
    );
    if (saved == true) {
      await _loadDay();
    }
  }

  Future<void> _archiveSlot(TimetableSlot slot) async {
    final id = slot.id;
    if (id == null) return;
    await DatabaseHelper.instance.archiveTimetableSlot(id);
    await _loadDay();
  }

  Future<void> _startFreshTimetable() async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Start a new timetable?'),
        content: const Text(
          'This clears your current active weekly lectures so you can add a new schedule. All past attendance records and monthly reports stay 100% safe.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(dialogContext, true),
            child: const Text('Start Fresh'),
          ),
        ],
      ),
    );
    if (confirmed != true) return;
    await DatabaseHelper.instance.archiveEntireWeeklyTimetable();
    await _loadDay();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return DraggableScrollableSheet(
      expand: false,
      initialChildSize: 0.85,
      maxChildSize: 0.95,
      minChildSize: 0.5,
      builder: (context, scrollController) {
        return Padding(
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Center(
                child: Container(
                  width: 40,
                  height: 4,
                  decoration: BoxDecoration(
                    color: theme.colorScheme.outlineVariant,
                    borderRadius: BorderRadius.circular(2),
                  ),
                ),
              ),
              const SizedBox(height: 12),
              Row(
                children: [
                  Expanded(
                    child: Text(
                      'Manage Timetable',
                      style: theme.textTheme.titleMedium?.copyWith(
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                  TextButton.icon(
                    onPressed: _startFreshTimetable,
                    icon: const Icon(Icons.restart_alt_rounded, size: 18),
                    label: const Text('New'),
                  ),
                ],
              ),
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 12,
                  vertical: 8,
                ),
                decoration: BoxDecoration(
                  color: const Color(0xFF16A34A).withOpacity(0.1),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: const Row(
                  children: [
                    Icon(
                      Icons.info_outline_rounded,
                      size: 16,
                      color: Color(0xFF15803D),
                    ),
                    SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        'Changing or removing slots never deletes stored attendance or monthly reports.',
                        style: TextStyle(
                          fontSize: 12,
                          color: Color(0xFF15803D),
                          fontWeight: FontWeight.w500,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 12),
              SizedBox(
                height: 38,
                child: ListView.separated(
                  scrollDirection: Axis.horizontal,
                  itemCount: _kShortDays.length,
                  separatorBuilder: (_, __) => const SizedBox(width: 6),
                  itemBuilder: (context, index) {
                    return ChoiceChip(
                      label: Text(_kShortDays[index]),
                      selected: _dayIndex == index,
                      onSelected: (_) {
                        setState(() {
                          _dayIndex = index;
                          _loading = true;
                        });
                        _loadDay();
                      },
                    );
                  },
                ),
              ),
              const SizedBox(height: 12),
              Expanded(
                child: _loading
                    ? const Center(child: CircularProgressIndicator())
                    : _daySlots.isEmpty
                        ? Center(
                            child: Text(
                              'No regular lectures on $_selectedDay.',
                              style: theme.textTheme.bodyMedium?.copyWith(
                                color: theme.colorScheme.onSurfaceVariant,
                              ),
                            ),
                          )
                        : ListView.builder(
                            controller: scrollController,
                            itemCount: _daySlots.length,
                            itemBuilder: (context, index) {
                              final slot = _daySlots[index];
                              return Card(
                                margin: const EdgeInsets.only(bottom: 8),
                                child: ListTile(
                                  title: Text(
                                    slot.subjectName,
                                    style: const TextStyle(
                                      fontWeight: FontWeight.w700,
                                    ),
                                  ),
                                  subtitle: Text(
                                    '${slot.subjectCode} • ${_formatDisplayTime(slot.startTime)} – ${_formatDisplayTime(slot.endTime)}',
                                  ),
                                  trailing: Row(
                                    mainAxisSize: MainAxisSize.min,
                                    children: [
                                      IconButton(
                                        tooltip: 'Replace lecture',
                                        onPressed: () => _openEditSlot(slot),
                                        icon: const Icon(
                                          Icons.edit_outlined,
                                          size: 20,
                                        ),
                                      ),
                                      IconButton(
                                        tooltip: 'Archive from schedule',
                                        onPressed: () => _archiveSlot(slot),
                                        icon: const Icon(
                                          Icons.archive_outlined,
                                          size: 20,
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              );
                            },
                          ),
              ),
              const SizedBox(height: 10),
              FilledButton.icon(
                onPressed: _openAddLecture,
                icon: const Icon(Icons.add_rounded),
                label: Text('Add Lecture on $_selectedDay'),
              ),
            ],
          ),
        );
      },
    );
  }
}

// ---- Reusable Add / Replace / Extra Lecture Form Sheet ----
class _LectureFormSheet extends StatefulWidget {
  final String title;
  final String subtitle;
  final String fixedDay;
  final bool isExtra;
  final String? extraDate;
  final TimetableSlot? replacingSlot;
  final List<SubjectAttendanceStat> knownSubjects;

  const _LectureFormSheet({
    required this.title,
    required this.subtitle,
    required this.fixedDay,
    required this.isExtra,
    this.extraDate,
    this.replacingSlot,
    required this.knownSubjects,
  });

  @override
  State<_LectureFormSheet> createState() => _LectureFormSheetState();
}

class _LectureFormSheetState extends State<_LectureFormSheet> {
  final _formKey = GlobalKey<FormState>();
  late final TextEditingController _codeController;
  late final TextEditingController _nameController;
  late TimeOfDay _startTime;
  late TimeOfDay _endTime;
  String? _timeError;
  bool _saving = false;

  @override
  void initState() {
    super.initState();
    final old = widget.replacingSlot;
    _codeController = TextEditingController(text: old?.subjectCode ?? '');
    _nameController = TextEditingController(text: old?.subjectName ?? '');
    _startTime = old != null
        ? _parseTime(old.startTime, const TimeOfDay(hour: 9, minute: 0))
        : const TimeOfDay(hour: 9, minute: 0);
    _endTime = old != null
        ? _parseTime(old.endTime, const TimeOfDay(hour: 10, minute: 0))
        : const TimeOfDay(hour: 10, minute: 0);
  }

  TimeOfDay _parseTime(String hhmm, TimeOfDay fallback) {
    final parts = hhmm.split(':');
    if (parts.length != 2) return fallback;
    final h = int.tryParse(parts[0]);
    final m = int.tryParse(parts[1]);
    if (h == null || m == null) return fallback;
    return TimeOfDay(hour: h, minute: m);
  }

  String _toHhMm(TimeOfDay t) {
    return '${t.hour.toString().padLeft(2, '0')}:${t.minute.toString().padLeft(2, '0')}';
  }

  @override
  void dispose() {
    _codeController.dispose();
    _nameController.dispose();
    super.dispose();
  }

  Future<void> _pickTime(bool isStart) async {
    final picked = await showTimePicker(
      context: context,
      initialTime: isStart ? _startTime : _endTime,
    );
    if (picked == null) return;
    setState(() {
      if (isStart) {
        _startTime = picked;
      } else {
        _endTime = picked;
      }
      _timeError = null;
    });
  }

  Future<void> _save() async {
    if (!_formKey.currentState!.validate() || _saving) return;

    final startMinutes = _startTime.hour * 60 + _startTime.minute;
    final endMinutes = _endTime.hour * 60 + _endTime.minute;
    if (endMinutes <= startMinutes) {
      setState(() {
        _timeError = 'End time must be after start time';
      });
      return;
    }

    setState(() {
      _saving = true;
    });

    final newSlot = TimetableSlot(
      dayOfWeek: widget.fixedDay,
      subjectCode: _codeController.text.trim().toUpperCase(),
      subjectName: _nameController.text.trim(),
      startTime: _toHhMm(_startTime),
      endTime: _toHhMm(_endTime),
      isExtra: widget.isExtra,
      extraDate: widget.extraDate,
      isActive: true,
    );

    final db = DatabaseHelper.instance;
    if (widget.replacingSlot != null && widget.replacingSlot!.id != null) {
      await db.replaceTimetableSlot(
        oldSlotId: widget.replacingSlot!.id!,
        newSlot: newSlot,
      );
    } else {
      await db.addTimetableSlot(newSlot);
    }

    if (!mounted) return;
    Navigator.of(context).pop(true);
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final bottomInset = MediaQuery.of(context).viewInsets.bottom;

    return Padding(
      padding: EdgeInsets.fromLTRB(20, 20, 20, 20 + bottomInset),
      child: SingleChildScrollView(
        child: Form(
          key: _formKey,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                widget.title,
                style: theme.textTheme.titleMedium?.copyWith(
                  fontWeight: FontWeight.w700,
                ),
              ),
              const SizedBox(height: 4),
              Text(
                widget.subtitle,
                style: theme.textTheme.bodySmall?.copyWith(
                  color: theme.colorScheme.onSurfaceVariant,
                ),
              ),
              if (widget.knownSubjects.isNotEmpty) ...[
                const SizedBox(height: 12),
                Text(
                  'Quick pick',
                  style: theme.textTheme.labelMedium?.copyWith(
                    fontWeight: FontWeight.w600,
                  ),
                ),
                const SizedBox(height: 6),
                Wrap(
                  spacing: 6,
                  runSpacing: 6,
                  children: widget.knownSubjects.take(8).map((sub) {
                    return ActionChip(
                      label: Text('${sub.subjectCode} • ${sub.subjectName}'),
                      onPressed: () {
                        setState(() {
                          _codeController.text = sub.subjectCode;
                          _nameController.text = sub.subjectName;
                        });
                      },
                    );
                  }).toList(),
                ),
              ],
              const SizedBox(height: 14),
              TextFormField(
                controller: _codeController,
                textCapitalization: TextCapitalization.characters,
                decoration: InputDecoration(
                  labelText: 'Subject Code (e.g., BSC101)',
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(12),
                  ),
                ),
                validator: (v) =>
                    (v == null || v.trim().isEmpty) ? 'Enter subject code' : null,
              ),
              const SizedBox(height: 12),
              TextFormField(
                controller: _nameController,
                textCapitalization: TextCapitalization.words,
                decoration: InputDecoration(
                  labelText: 'Subject Name (e.g., Applied Maths-I)',
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(12),
                  ),
                ),
                validator: (v) =>
                    (v == null || v.trim().isEmpty) ? 'Enter subject name' : null,
              ),
              const SizedBox(height: 12),
              Row(
                children: [
                  Expanded(
                    child: OutlinedButton.icon(
                      onPressed: () => _pickTime(true),
                      icon: const Icon(Icons.access_time_rounded, size: 18),
                      label: Text('Start: ${_formatDisplayTime(_toHhMm(_startTime))}'),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: OutlinedButton.icon(
                      onPressed: () => _pickTime(false),
                      icon: const Icon(Icons.access_time_rounded, size: 18),
                      label: Text('End: ${_formatDisplayTime(_toHhMm(_endTime))}'),
                    ),
                  ),
                ],
              ),
              if (_timeError != null) ...[
                const SizedBox(height: 6),
                Text(
                  _timeError!,
                  style: const TextStyle(color: Color(0xFFDC2626), fontSize: 12),
                ),
              ],
              const SizedBox(height: 16),
              FilledButton.icon(
                onPressed: _saving ? null : _save,
                icon: const Icon(Icons.check_rounded),
                label: Text(
                  widget.replacingSlot != null
                      ? 'Save Replacement'
                      : 'Save Lecture',
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
