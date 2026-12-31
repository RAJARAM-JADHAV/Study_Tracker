import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../db/database_helper.dart';
import '../models/study_models.dart';
import '../widgets/circular_gauge.dart';

class HomeScreen extends StatefulWidget {
  final String userName;
  final String greetingPrefix;
  final int semester;
  final VoidCallback onOpenSettings;

  const HomeScreen({
    super.key,
    required this.userName,
    required this.greetingPrefix,
    required this.semester,
    required this.onOpenSettings,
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
  double _syllabusPercent = 0.0;
  List<TaskItem> _alerts = [];
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    _loadDashboard();
  }

  String get _todayQuote {
    final int dayIndex = DateTime.now().day % _dailyQuotes.length;
    return _dailyQuotes[dayIndex];
  }

  String get _greetingText {
    final String name = widget.userName.trim().isEmpty
        ? 'Student'
        : widget.userName.trim();
    final String prefix = widget.greetingPrefix.trim();
    if (prefix.isEmpty) {
      return 'Hello $name';
    }
    return 'Hello $prefix $name';
  }

  Future<void> _loadDashboard() async {
    final DateTime now = DateTime.now();
    final String yearMonth = DateFormat('yyyy-MM').format(now);
    final String today = DateFormat('yyyy-MM-dd').format(now);

    final AttendanceSummary monthly =
        await DatabaseHelper.instance.getMonthlyAttendance(yearMonth);
    final AttendanceSummary overall =
        await DatabaseHelper.instance.getOverallAttendance();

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
      where: 'status != ? AND date >= ?',
      whereArgs: ['done', today],
      orderBy: 'date ASC',
      limit: 5,
    );
    final alerts = taskRows.map((row) => TaskItem.fromMap(row)).toList();

    if (!mounted) return;
    setState(() {
      _monthlyAttendance = monthly;
      _overallAttendance = overall;
      _syllabusPercent = syllabusPct;
      _alerts = alerts;
      _loading = false;
    });
  }

  @override
  Widget build(BuildContext context) {
    final ThemeData theme = Theme.of(context);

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
                    child: Padding(
                      padding: const EdgeInsets.all(16),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'Today\'s Tasks & Upcoming Assignments',
                            style: theme.textTheme.titleSmall?.copyWith(
                              fontWeight: FontWeight.w700,
                            ),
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
                              (TaskItem item) => ListTile(
                                dense: true,
                                contentPadding: EdgeInsets.zero,
                                leading: Icon(
                                  item.type == 'assignment'
                                      ? Icons.assignment_late_outlined
                                      : Icons.check_circle_outline,
                                  color: theme.colorScheme.primary,
                                ),
                                title: Text(item.title),
                                subtitle: Text(
                                  '${item.type.toUpperCase()} • ${item.date}',
                                ),
                              ),
                            ),
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(height: 12),

                  // Attendance Overview (Monthly + Overall)
                  Card(
                    child: Padding(
                      padding: const EdgeInsets.all(16),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'Attendance Overview',
                            style: theme.textTheme.titleSmall?.copyWith(
                              fontWeight: FontWeight.w700,
                            ),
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
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(height: 12),

                  // Syllabus Progress Card
                  Card(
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
                        ],
                      ),
                    ),
                  ),
                ],
              ),
            ),
    );
  }
}
