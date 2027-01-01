import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../db/database_helper.dart';
import '../models/study_models.dart';
import '../widgets/circular_gauge.dart';
import 'monthly_reports_screen.dart';

class HomeScreen extends StatefulWidget {
  final String userName;
  final String greetingPrefix;
  final int semester;
  final VoidCallback onOpenSettings;
  final void Function(int tabIndex)? onOpenTab;

  const HomeScreen({
    super.key,
    required this.userName,
    required this.greetingPrefix,
    required this.semester,
    required this.onOpenSettings,
    this.onOpenTab,
  });

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  static const List<String> _dailyQuotes = [
    'Small daily progress beats last-minute cramming.',
    'Consistency turns tough engineering subjects into habits.',
    'Show up today—your future semester self will thank you.',
    'Focus on one topic deeply instead of rushing ten.',
    'Attendance + steady revision = stress-free exams.',
    'Every solved PYQ brings you one step closer to mastery.',
    'Discipline is choosing what you want most over what you want now.',
  ];

  AttendanceSummary _monthlyAttendance =
      const AttendanceSummary(attended: 0, total: 0);
  AttendanceSummary _overallAttendance =
      const AttendanceSummary(attended: 0, total: 0);
  String? _todayDayStatus;
  double _syllabusPercent = 0.0;
  int _todayFocusSeconds = 0;
  List<TaskItem> _alerts = [];
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    _loadDashboard();
  }

  String get _todayQuote {
    final dayIndex = DateTime.now().day % _dailyQuotes.length;
    return _dailyQuotes[dayIndex];
  }

  String get _greetingText {
    final name = widget.userName.trim().isEmpty
        ? 'Student'
        : widget.userName.trim();
    final prefix = widget.greetingPrefix.trim();
    if (prefix.isEmpty) {
      return 'Hello $name';
    }
    return 'Hello $prefix $name';
  }

  Future<void> _loadDashboard() async {
    final now = DateTime.now();
    final yearMonth = DateFormat('yyyy-MM').format(now);
    final today = DateFormat('yyyy-MM-dd').format(now);

    final monthly =
        await DatabaseHelper.instance.getMonthlyAttendance(yearMonth);
    final overall = await DatabaseHelper.instance.getOverallAttendance();
    final todayStatus = await DatabaseHelper.instance.getDayStatus(today);
    final todayFocus =
        await DatabaseHelper.instance.getFocusSecondsForDate(today);

    final db = await DatabaseHelper.instance.database;

    final syllabusRows = await db.query('syllabus_items');
    int completedTopics = 0;
    for (final row in syllabusRows) {
      if ((row['is_completed'] as int? ?? 0) == 1) {
        completedTopics++;
      }
    }
    final double syllabusPct = syllabusRows.isEmpty
        ? 0.0
        : (completedTopics / syllabusRows.length) * 100.0;

    final taskRows = await db.query(
      'tasks',
      where: 'status != ?',
      whereArgs: ['done'],
      orderBy: 'date ASC',
      limit: 5,
    );
    final alerts = taskRows.map((row) => TaskItem.fromMap(row)).toList();

    if (!mounted) return;
    setState(() {
      _monthlyAttendance = monthly;
      _overallAttendance = overall;
      _todayDayStatus = todayStatus;
      _syllabusPercent = syllabusPct;
      _todayFocusSeconds = todayFocus;
      _alerts = alerts;
      _loading = false;
    });
  }

  String _formatFocusShort(int totalSec) {
    final hours = totalSec ~/ 3600;
    final mins = (totalSec % 3600) ~/ 60;
    if (hours > 0) return '${hours}h ${mins}m';
    if (mins > 0) return '${mins}m';
    if (totalSec > 0) return '${totalSec}s';
    return '0m';
  }

  String _dayStatusLabel(String status) {
    if (status == 'holiday') return 'Holiday Today';
    if (status == 'exam') return 'Exam Day Today';
    return 'Absent All Today';
  }

  Color _dayStatusColor(String status) {
    if (status == 'holiday') return const Color(0xFF0284C7);
    if (status == 'exam') return const Color(0xFF7C3AED);
    return const Color(0xFFDC2626);
  }

  String _taskDueTag(String isoDate) {
    final parts = isoDate.split('-');
    if (parts.length != 3) return isoDate;
    final y = int.tryParse(parts[0]);
    final m = int.tryParse(parts[1]);
    final d = int.tryParse(parts[2]);
    if (y == null || m == null || d == null) return isoDate;
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final due = DateTime(y, m, d);
    final diff = due.difference(today).inDays;
    if (diff < 0) return 'Overdue';
    if (diff == 0) return 'Today';
    if (diff == 1) return 'Tomorrow';
    return DateFormat('d MMM').format(due);
  }

  Color _taskDueColor(String isoDate, ThemeData theme) {
    final parts = isoDate.split('-');
    if (parts.length != 3) return theme.colorScheme.onSurfaceVariant;
    final y = int.tryParse(parts[0]);
    final m = int.tryParse(parts[1]);
    final d = int.tryParse(parts[2]);
    if (y == null || m == null || d == null) {
      return theme.colorScheme.onSurfaceVariant;
    }
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final due = DateTime(y, m, d);
    final diff = due.difference(today).inDays;
    if (diff <= 0) return const Color(0xFFDC2626);
    if (diff <= 3) return const Color(0xFFD97706);
    return theme.colorScheme.primary;
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return Scaffold(
      appBar: AppBar(
        title: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              _greetingText,
              style: theme.textTheme.titleMedium?.copyWith(
                fontWeight: FontWeight.w700,
              ),
            ),
            Text(
              'Semester ${widget.semester} • ${DateFormat('EEE, d MMM').format(DateTime.now())}',
              style: theme.textTheme.bodySmall?.copyWith(
                color: theme.colorScheme.onSurfaceVariant,
              ),
            ),
          ],
        ),
        actions: [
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
              onRefresh: _loadDashboard,
              child: ListView(
                padding: const EdgeInsets.all(16),
                children: [
                  // Daily Quote Card
                  Card(
                    child: Padding(
                      padding: const EdgeInsets.all(16),
                      child: Row(
                        children: [
                          Icon(
                            Icons.auto_awesome_rounded,
                            color: theme.colorScheme.primary,
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Text(
                              _todayQuote,
                              style: theme.textTheme.bodyMedium?.copyWith(
                                fontStyle: FontStyle.italic,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(height: 12),

                  // Today's Tasks & Upcoming Assignments Card
                  Card(
                    clipBehavior: Clip.antiAlias,
                    child: InkWell(
                      onTap: widget.onOpenTab != null
                          ? () => widget.onOpenTab!(3)
                          : null,
                      child: Padding(
                        padding: const EdgeInsets.all(16),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              children: [
                                Expanded(
                                  child: Text(
                                    'Today\'s Tasks & Upcoming Assignments',
                                    style: theme.textTheme.titleSmall?.copyWith(
                                      fontWeight: FontWeight.w700,
                                    ),
                                  ),
                                ),
                                Icon(
                                  Icons.chevron_right_rounded,
                                  size: 18,
                                  color: theme.colorScheme.primary,
                                ),
                              ],
                            ),
                            const SizedBox(height: 8),
                            if (_alerts.isEmpty)
                              Text(
                                'All caught up! No pending tasks or submissions.',
                                style: theme.textTheme.bodySmall?.copyWith(
                                  color: theme.colorScheme.onSurfaceVariant,
                                ),
                              )
                            else
                              ..._alerts.map(
                                (item) {
                                  final tagColor =
                                      _taskDueColor(item.date, theme);
                                  return ListTile(
                                    dense: true,
                                    contentPadding: EdgeInsets.zero,
                                    leading: Icon(
                                      item.type == 'assignment'
                                          ? Icons.assignment_late_outlined
                                          : Icons.check_circle_outline,
                                      color: tagColor,
                                    ),
                                    title: Text(
                                      item.title,
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                    ),
                                    subtitle: Text(
                                      '${item.type.toUpperCase()}${item.subjectCode != null && item.subjectCode!.isNotEmpty ? ' • ${item.subjectCode}' : ''}',
                                    ),
                                    trailing: Container(
                                      padding: const EdgeInsets.symmetric(
                                        horizontal: 8,
                                        vertical: 3,
                                      ),
                                      decoration: BoxDecoration(
                                        color: tagColor.withOpacity(0.14),
                                        borderRadius: BorderRadius.circular(10),
                                      ),
                                      child: Text(
                                        _taskDueTag(item.date),
                                        style: TextStyle(
                                          fontSize: 10.5,
                                          fontWeight: FontWeight.w700,
                                          color: tagColor,
                                        ),
                                      ),
                                    ),
                                  );
                                },
                              ),
                          ],
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(height: 12),

                  // Attendance Overview (tap to open Monthly Reports)
                  Card(
                    clipBehavior: Clip.antiAlias,
                    child: InkWell(
                      onTap: () {
                        Navigator.of(context).push(
                          MaterialPageRoute<void>(
                            builder: (_) => const MonthlyReportsScreen(),
                          ),
                        );
                      },
                      child: Padding(
                        padding: const EdgeInsets.all(16),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              children: [
                                Expanded(
                                  child: Text(
                                    'Attendance Overview',
                                    style: theme.textTheme.titleSmall?.copyWith(
                                      fontWeight: FontWeight.w700,
                                    ),
                                  ),
                                ),
                                if (_todayDayStatus != null)
                                  Container(
                                    margin: const EdgeInsets.only(right: 6),
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 8,
                                      vertical: 3,
                                    ),
                                    decoration: BoxDecoration(
                                      color: _dayStatusColor(_todayDayStatus!)
                                          .withOpacity(0.14),
                                      borderRadius: BorderRadius.circular(12),
                                    ),
                                    child: Text(
                                      _dayStatusLabel(_todayDayStatus!),
                                      style: TextStyle(
                                        fontSize: 10.5,
                                        fontWeight: FontWeight.w700,
                                        color:
                                            _dayStatusColor(_todayDayStatus!),
                                      ),
                                    ),
                                  ),
                                Text(
                                  'Reports',
                                  style: theme.textTheme.labelSmall?.copyWith(
                                    color: theme.colorScheme.primary,
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                                Icon(
                                  Icons.chevron_right_rounded,
                                  size: 16,
                                  color: theme.colorScheme.primary,
                                ),
                              ],
                            ),
                            const SizedBox(height: 16),
                            Row(
                              mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                              children: [
                                CircularGauge(
                                  percentage: _monthlyAttendance.percentage,
                                  size: 84,
                                  strokeWidth: 8,
                                  label: 'This Month',
                                ),
                                CircularGauge(
                                  percentage: _overallAttendance.percentage,
                                  size: 84,
                                  strokeWidth: 8,
                                  label: 'Overall Sem',
                                ),
                              ],
                            ),
                            if (_monthlyAttendance.total > 0) ...[
                              const SizedBox(height: 12),
                              Center(
                                child: Text(
                                  _monthlyAttendance.percentage >= 75
                                      ? 'Safe zone! Buffer: ${_monthlyAttendance.canSkipAt75} lecture(s).'
                                      : 'Attend next ${_monthlyAttendance.neededFor75} lecture(s) to hit 75%.',
                                  style: theme.textTheme.labelSmall?.copyWith(
                                    color: _monthlyAttendance.percentage >= 75
                                        ? const Color(0xFF16A34A)
                                        : const Color(0xFFDC2626),
                                    fontWeight: FontWeight.w600,
                                  ),
                                ),
                              ),
                            ],
                          ],
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(height: 12),

                  // Syllabus Progress Card
                  Card(
                    clipBehavior: Clip.antiAlias,
                    child: InkWell(
                      onTap: widget.onOpenTab != null
                          ? () => widget.onOpenTab!(2)
                          : null,
                      child: Padding(
                        padding: const EdgeInsets.all(16),
                        child: Row(
                          children: [
                            CircularGauge(
                              percentage: _syllabusPercent,
                              size: 72,
                              strokeWidth: 7,
                              color: theme.colorScheme.primary,
                            ),
                            const SizedBox(width: 16),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    'Syllabus Completion',
                                    style: theme.textTheme.titleSmall?.copyWith(
                                      fontWeight: FontWeight.w700,
                                    ),
                                  ),
                                  const SizedBox(height: 4),
                                  Text(
                                    'Track subjects, modules, topics & PYQs in the Syllabus tab.',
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
                  const SizedBox(height: 12),

                  // Today's Focus Hours Card
                  Card(
                    clipBehavior: Clip.antiAlias,
                    child: InkWell(
                      onTap: widget.onOpenTab != null
                          ? () => widget.onOpenTab!(4)
                          : null,
                      child: Padding(
                        padding: const EdgeInsets.all(16),
                        child: Row(
                          children: [
                            Container(
                              padding: const EdgeInsets.all(12),
                              decoration: BoxDecoration(
                                color: theme.colorScheme.primaryContainer,
                                borderRadius: BorderRadius.circular(16),
                              ),
                              child: Icon(
                                Icons.timer_outlined,
                                size: 28,
                                color: theme.colorScheme.onPrimaryContainer,
                              ),
                            ),
                            const SizedBox(width: 16),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    'Today\'s Focus',
                                    style: theme.textTheme.titleSmall?.copyWith(
                                      fontWeight: FontWeight.w700,
                                    ),
                                  ),
                                  const SizedBox(height: 2),
                                  Text(
                                    _todayFocusSeconds == 0
                                        ? 'Start a focus timer or stopwatch session.'
                                        : '${_formatFocusShort(_todayFocusSeconds)} logged today — keep it going!',
                                    style: theme.textTheme.bodySmall?.copyWith(
                                      color: theme.colorScheme.onSurfaceVariant,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            Text(
                              _formatFocusShort(_todayFocusSeconds),
                              style: theme.textTheme.titleMedium?.copyWith(
                                fontWeight: FontWeight.w700,
                                color: theme.colorScheme.primary,
                              ),
                            ),
                            const SizedBox(width: 4),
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
