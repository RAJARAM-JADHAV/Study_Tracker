import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../db/database_helper.dart';
import '../models/study_models.dart';
import '../widgets/circular_gauge.dart';

class MonthlyReportsScreen extends StatefulWidget {
  const MonthlyReportsScreen({super.key});

  @override
  State<MonthlyReportsScreen> createState() => _MonthlyReportsScreenState();
}

class _MonthlyReportsScreenState extends State<MonthlyReportsScreen> {
  List<MonthlyReport> _reports = [];
  String? _expandedMonth;
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    _loadReports();
  }

  Future<void> _loadReports() async {
    setState(() {
      _loading = true;
    });
    final list = await DatabaseHelper.instance.getAllMonthlyReports();
    if (!mounted) return;
    setState(() {
      _reports = list;
      _expandedMonth ??= list.isNotEmpty ? list.first.yearMonth : null;
      _loading = false;
    });
  }

  String _formatMonthTitle(String yearMonth) {
    final parts = yearMonth.split('-');
    if (parts.length == 2) {
      final year = int.tryParse(parts[0]) ?? DateTime.now().year;
      final month = int.tryParse(parts[1]) ?? DateTime.now().month;
      return DateFormat('MMMM yyyy').format(DateTime(year, month));
    }
    return yearMonth;
  }

  String _motivationText(MonthlyReport report) {
    if (report.total == 0) {
      return 'Mark your first lecture to start building this report.';
    }
    if (report.percentage >= 85) {
      return 'Awesome momentum! You can safely skip ${report.canSkipAt75} lecture(s).';
    }
    if (report.percentage >= 75) {
      return 'Safe zone! ${report.canSkipAt75 == 0 ? "Stay steady next class." : "Buffer: ${report.canSkipAt75} lecture(s)."}';
    }
    if (report.percentage >= 60) {
      return 'Almost there — attend the next ${report.neededFor75} lecture(s) for 75%.';
    }
    return 'Comeback mode — next ${report.neededFor75} lecture(s) bring you to 75%.';
  }

  Color _badgeColor(MonthlyReport report) {
    if (report.total == 0) return const Color(0xFF64748B);
    if (report.percentage >= 75) return const Color(0xFF16A34A);
    if (report.percentage >= 60) return const Color(0xFFF59E0B);
    return const Color(0xFFDC2626);
  }

  IconData _badgeIcon(MonthlyReport report) {
    if (report.total == 0) return Icons.bolt_rounded;
    if (report.percentage >= 85) return Icons.celebration_rounded;
    if (report.percentage >= 75) return Icons.trending_up_rounded;
    return Icons.warning_amber_rounded;
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return Scaffold(
      appBar: AppBar(
        title: const Text('Monthly Reports'),
        actions: [
          IconButton(
            tooltip: 'Refresh Reports',
            onPressed: _loadReports,
            icon: const Icon(Icons.refresh_rounded),
          ),
        ],
      ),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : RefreshIndicator(
              onRefresh: _loadReports,
              child: ListView(
                padding: const EdgeInsets.all(16),
                children: [
                  // Lightweight storage info chip
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 14,
                      vertical: 10,
                    ),
                    decoration: BoxDecoration(
                      color: theme.colorScheme.primaryContainer.withOpacity(0.45),
                      borderRadius: BorderRadius.circular(14),
                    ),
                    child: Row(
                      children: [
                        Icon(
                          Icons.auto_awesome_rounded,
                          size: 18,
                          color: theme.colorScheme.primary,
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: Text(
                            'Saved automatically each month — lightweight offline summaries unaffected by timetable changes.',
                            style: theme.textTheme.bodySmall?.copyWith(
                              color: theme.colorScheme.onSurface,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 14),
                  ..._reports.map((report) {
                    final isExpanded = _expandedMonth == report.yearMonth;
                    final accent = _badgeColor(report);
                    final absentLectures = report.total - report.attended;

                    return Card(
                      margin: const EdgeInsets.only(bottom: 12),
                      clipBehavior: Clip.antiAlias,
                      child: InkWell(
                        onTap: () {
                          setState(() {
                            _expandedMonth =
                                isExpanded ? null : report.yearMonth;
                          });
                        },
                        child: Padding(
                          padding: const EdgeInsets.all(16),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Row(
                                children: [
                                  CircularGauge(
                                    percentage: report.percentage,
                                    size: 68,
                                    strokeWidth: 7,
                                    color: accent,
                                  ),
                                  const SizedBox(width: 14),
                                  Expanded(
                                    child: Column(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.start,
                                      children: [
                                        Row(
                                          children: [
                                            Expanded(
                                              child: Text(
                                                _formatMonthTitle(
                                                  report.yearMonth,
                                                ),
                                                style: theme
                                                    .textTheme.titleMedium
                                                    ?.copyWith(
                                                  fontWeight: FontWeight.w700,
                                                ),
                                              ),
                                            ),
                                            AnimatedRotation(
                                              turns: isExpanded ? 0.5 : 0.0,
                                              duration: const Duration(
                                                milliseconds: 220,
                                              ),
                                              child: const Icon(
                                                Icons.expand_more_rounded,
                                              ),
                                            ),
                                          ],
                                        ),
                                        const SizedBox(height: 4),
                                        Text(
                                          '${report.attended} / ${report.total} lectures attended',
                                          style: theme.textTheme.bodySmall
                                              ?.copyWith(
                                            color: theme
                                                .colorScheme.onSurfaceVariant,
                                          ),
                                        ),
                                        const SizedBox(height: 6),
                                        Row(
                                          crossAxisAlignment:
                                              CrossAxisAlignment.start,
                                          children: [
                                            Icon(
                                              _badgeIcon(report),
                                              size: 16,
                                              color: accent,
                                            ),
                                            const SizedBox(width: 6),
                                            Expanded(
                                              child: Text(
                                                _motivationText(report),
                                                style: theme
                                                    .textTheme.labelSmall
                                                    ?.copyWith(
                                                  color: accent,
                                                  fontWeight: FontWeight.w600,
                                                ),
                                              ),
                                            ),
                                          ],
                                        ),
                                      ],
                                    ),
                                  ),
                                ],
                              ),
                              const SizedBox(height: 12),
                              Wrap(
                                spacing: 8,
                                runSpacing: 6,
                                children: [
                                  _StatChip(
                                    label: 'Present ${report.attended}',
                                    color: const Color(0xFF16A34A),
                                  ),
                                  _StatChip(
                                    label: 'Absent $absentLectures',
                                    color: const Color(0xFFDC2626),
                                  ),
                                  if (report.holidayDays > 0)
                                    _StatChip(
                                      label: 'Holidays ${report.holidayDays}',
                                      color: const Color(0xFF0284C7),
                                    ),
                                  if (report.examDays > 0)
                                    _StatChip(
                                      label: 'Exams ${report.examDays}',
                                      color: const Color(0xFF7C3AED),
                                    ),
                                  if (report.absentDays > 0)
                                    _StatChip(
                                      label: 'Full Absent ${report.absentDays}',
                                      color: const Color(0xFFB91C1C),
                                    ),
                                ],
                              ),
                              AnimatedSize(
                                duration: const Duration(milliseconds: 260),
                                curve: Curves.easeOutCubic,
                                child: isExpanded
                                    ? Padding(
                                        padding: const EdgeInsets.only(top: 16),
                                        child: Column(
                                          crossAxisAlignment:
                                              CrossAxisAlignment.start,
                                          children: [
                                            const Divider(height: 1),
                                            const SizedBox(height: 12),
                                            Text(
                                              'Subject Breakdown',
                                              style: theme.textTheme.labelLarge
                                                  ?.copyWith(
                                                fontWeight: FontWeight.w700,
                                              ),
                                            ),
                                            const SizedBox(height: 10),
                                            if (report.subjects.isEmpty)
                                              Text(
                                                'No lectures recorded in this month yet.',
                                                style: theme.textTheme.bodySmall
                                                    ?.copyWith(
                                                  color: theme.colorScheme
                                                      .onSurfaceVariant,
                                                ),
                                              )
                                            else
                                              ...report.subjects.map((sub) {
                                                final subColor = sub
                                                            .percentage >=
                                                        75
                                                    ? const Color(0xFF16A34A)
                                                    : (sub.percentage >= 60
                                                        ? const Color(
                                                            0xFFF59E0B,
                                                          )
                                                        : const Color(
                                                            0xFFDC2626,
                                                          ));
                                                return Padding(
                                                  padding:
                                                      const EdgeInsets.only(
                                                    bottom: 10,
                                                  ),
                                                  child: Column(
                                                    crossAxisAlignment:
                                                        CrossAxisAlignment
                                                            .start,
                                                    children: [
                                                      Row(
                                                        children: [
                                                          Expanded(
                                                            child: Text(
                                                              '${sub.subjectName} (${sub.subjectCode})',
                                                              maxLines: 1,
                                                              overflow:
                                                                  TextOverflow
                                                                      .ellipsis,
                                                              style: theme
                                                                  .textTheme
                                                                  .bodySmall
                                                                  ?.copyWith(
                                                                fontWeight:
                                                                    FontWeight
                                                                        .w600,
                                                              ),
                                                            ),
                                                          ),
                                                          Text(
                                                            '${sub.attended}/${sub.total} • ${sub.percentage.round()}%',
                                                            style: theme
                                                                .textTheme
                                                                .labelSmall
                                                                ?.copyWith(
                                                              color: subColor,
                                                              fontWeight:
                                                                  FontWeight
                                                                      .w700,
                                                            ),
                                                          ),
                                                        ],
                                                      ),
                                                      const SizedBox(height: 5),
                                                      TweenAnimationBuilder<
                                                          double>(
                                                        tween: Tween<double>(
                                                          begin: 0,
                                                          end: (sub.percentage /
                                                                  100.0)
                                                              .clamp(0.0, 1.0),
                                                        ),
                                                        duration:
                                                            const Duration(
                                                          milliseconds: 600,
                                                        ),
                                                        curve: Curves
                                                            .easeOutCubic,
                                                        builder: (
                                                          context,
                                                          value,
                                                          child,
                                                        ) {
                                                          return ClipRRect(
                                                            borderRadius:
                                                                BorderRadius
                                                                    .circular(
                                                                      8,
                                                                    ),
                                                            child:
                                                                LinearProgressIndicator(
                                                              value: value,
                                                              minHeight: 7,
                                                              backgroundColor:
                                                                  subColor
                                                                      .withOpacity(
                                                                        0.14,
                                                                      ),
                                                              valueColor:
                                                                  AlwaysStoppedAnimation<
                                                                      Color>(
                                                                subColor,
                                                              ),
                                                            ),
                                                          );
                                                        },
                                                      ),
                                                    ],
                                                  ),
                                                );
                                              }),
                                          ],
                                        ),
                                      )
                                    : const SizedBox.shrink(),
                              ),
                            ],
                          ),
                        ),
                      ),
                    );
                  }),
                ],
              ),
            ),
    );
  }
}

class _StatChip extends StatelessWidget {
  final String label;
  final Color color;

  const _StatChip({required this.label, required this.color});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(
        color: color.withOpacity(0.12),
        borderRadius: BorderRadius.circular(20),
      ),
      child: Text(
        label,
        style: TextStyle(
          color: color,
          fontSize: 11,
          fontWeight: FontWeight.w700,
        ),
      ),
    );
  }
}
