import 'dart:async';

import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../db/database_helper.dart';
import '../models/study_models.dart';
import '../services/notification_service.dart';

class FocusScreen extends StatefulWidget {
  final VoidCallback onOpenSettings;

  const FocusScreen({super.key, required this.onOpenSettings});

  @override
  State<FocusScreen> createState() => _FocusScreenState();
}

class _FocusScreenState extends State<FocusScreen> with WidgetsBindingObserver {
  static const String _prefMode = 'focus_mode';
  static const String _prefRunning = 'focus_running';
  static const String _prefStartedMs = 'focus_started_at_ms';
  static const String _prefAccumulated = 'focus_accumulated_sec';
  static const String _prefTarget = 'focus_target_sec';
  static const List<int> _presetMinutes = [15, 25, 45, 60, 90];

  String _mode = 'timer'; // 'timer' or 'stopwatch'
  bool _isRunning = false;
  int _startedAtMs = 0;
  int _accumulatedSeconds = 0;
  int _targetSeconds = 25 * 60;
  int _displayElapsed = 0;
  bool _completing = false;

  Timer? _ticker;
  int _todayTotalSec = 0;
  int _weekTotalSec = 0;
  int _allTimeSec = 0;
  List<DailyFocusTotal> _last7Days = [];
  List<FocusSession> _todaySessions = [];
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _initAll();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _ticker?.cancel();
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      _syncTick();
    }
  }

  Future<void> _initAll() async {
    await _restoreTimerState();
    await _loadStats();
    if (_isRunning) {
      _startTicker();
    }
    _syncTick();
  }

  Future<void> _restoreTimerState() async {
    final prefs = await SharedPreferences.getInstance();
    final savedMode = prefs.getString(_prefMode) ?? 'timer';
    final running = prefs.getBool(_prefRunning) ?? false;
    final startedMs = prefs.getInt(_prefStartedMs) ?? 0;
    final accumulated = prefs.getInt(_prefAccumulated) ?? 0;
    final target = prefs.getInt(_prefTarget) ?? (25 * 60);

    if (!mounted) return;
    setState(() {
      _mode = savedMode == 'stopwatch' ? 'stopwatch' : 'timer';
      _isRunning = running;
      _startedAtMs = startedMs;
      _accumulatedSeconds = accumulated;
      _targetSeconds = target < 60 ? 60 : target;
      _displayElapsed = _computeElapsed();
    });
  }

  Future<void> _persistTimerState() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_prefMode, _mode);
    await prefs.setBool(_prefRunning, _isRunning);
    await prefs.setInt(_prefStartedMs, _startedAtMs);
    await prefs.setInt(_prefAccumulated, _accumulatedSeconds);
    await prefs.setInt(_prefTarget, _targetSeconds);
  }

  Future<void> _loadStats() async {
    final now = DateTime.now();
    final todayIso = DateFormat('yyyy-MM-dd').format(now);
    final weekStartIso = DateFormat('yyyy-MM-dd')
        .format(DateTime(now.year, now.month, now.day - 6));

    final db = DatabaseHelper.instance;
    final todayTotal = await db.getFocusSecondsForDate(todayIso);
    final weekTotal = await db.getFocusSecondsBetween(weekStartIso, todayIso);
    final allTime = await db.getTotalFocusSeconds();
    final daily7 = await db.getDailyFocusTotals(7);
    final sessions = await db.getFocusSessionsForDate(todayIso);

    if (!mounted) return;
    setState(() {
      _todayTotalSec = todayTotal;
      _weekTotalSec = weekTotal;
      _allTimeSec = allTime;
      _last7Days = daily7;
      _todaySessions = sessions;
      _loading = false;
    });
  }

  int _computeElapsed() {
    var total = _accumulatedSeconds;
    if (_isRunning && _startedAtMs > 0) {
      final nowMs = DateTime.now().millisecondsSinceEpoch;
      final diff = (nowMs - _startedAtMs) ~/ 1000;
      if (diff > 0) {
        total += diff;
      }
    }
    return total;
  }

  void _startTicker() {
    _ticker?.cancel();
    _ticker = Timer.periodic(const Duration(seconds: 1), (_) {
      _syncTick();
    });
  }

  void _syncTick() {
    final elapsed = _computeElapsed();
    if (_mode == 'timer' && elapsed >= _targetSeconds && _isRunning) {
      _handleTimerCompleted();
      return;
    }
    if (!mounted) return;
    setState(() {
      _displayElapsed = elapsed;
    });
  }

  Future<void> _handleTimerCompleted() async {
    if (_completing) return;
    _completing = true;
    _ticker?.cancel();

    final completedSec = _targetSeconds;
    final minutes = completedSec ~/ 60;
    final todayIso = DateFormat('yyyy-MM-dd').format(DateTime.now());

    setState(() {
      _isRunning = false;
      _startedAtMs = 0;
      _accumulatedSeconds = 0;
      _displayElapsed = 0;
    });
    await _persistTimerState();

    await DatabaseHelper.instance.insertFocusSession(
      FocusSession(
        date: todayIso,
        durationSeconds: completedSec,
        mode: 'timer',
      ),
    );
    await NotificationService.instance.showFocusCompleteNotification(minutes);
    await _loadStats();

    _completing = false;
    if (!mounted) return;
    _showToast('Awesome! Saved $minutes-minute focus session.');
  }

  Future<void> _toggleStartPause() async {
    if (_isRunning) {
      final current = _computeElapsed();
      _ticker?.cancel();
      setState(() {
        _isRunning = false;
        _accumulatedSeconds = current;
        _startedAtMs = 0;
        _displayElapsed = current;
      });
      await _persistTimerState();
    } else {
      final nowMs = DateTime.now().millisecondsSinceEpoch;
      setState(() {
        _isRunning = true;
        _startedAtMs = nowMs;
      });
      await _persistTimerState();
      _startTicker();
    }
  }

  Future<void> _reset() async {
    _ticker?.cancel();
    setState(() {
      _isRunning = false;
      _startedAtMs = 0;
      _accumulatedSeconds = 0;
      _displayElapsed = 0;
    });
    await _persistTimerState();
  }

  Future<void> _saveCurrentSession() async {
    final elapsed = _computeElapsed();
    if (elapsed < 10) {
      _showToast('Study at least 10 seconds before saving.');
      return;
    }

    _ticker?.cancel();
    final todayIso = DateFormat('yyyy-MM-dd').format(DateTime.now());
    await DatabaseHelper.instance.insertFocusSession(
      FocusSession(
        date: todayIso,
        durationSeconds: elapsed,
        mode: _mode,
      ),
    );

    setState(() {
      _isRunning = false;
      _startedAtMs = 0;
      _accumulatedSeconds = 0;
      _displayElapsed = 0;
    });
    await _persistTimerState();
    await _loadStats();
    if (!mounted) return;
    _showToast('Saved ${_formatDurationShort(elapsed)} focus session!');
  }

  Future<void> _switchMode(String newMode) async {
    if (newMode == _mode) return;
    if (_isRunning || _displayElapsed > 0) {
      _showToast('Reset or save your current session first.');
      return;
    }
    setState(() {
      _mode = newMode;
    });
    await _persistTimerState();
  }

  Future<void> _selectPreset(int minutes) async {
    if (_isRunning || _displayElapsed > 0) {
      _showToast('Reset or save before changing duration.');
      return;
    }
    setState(() {
      _targetSeconds = minutes * 60;
    });
    await _persistTimerState();
  }

  Future<void> _openCustomMinutesDialog() async {
    if (_isRunning || _displayElapsed > 0) {
      _showToast('Reset or save before changing duration.');
      return;
    }
    final controller =
        TextEditingController(text: '${_targetSeconds ~/ 60}');
    final minutes = await showDialog<int>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Custom Timer (minutes)'),
        content: TextField(
          controller: controller,
          keyboardType: TextInputType.number,
          autofocus: true,
          decoration: const InputDecoration(
            hintText: 'Enter 1 to 180',
            suffixText: 'min',
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () {
              final value = int.tryParse(controller.text.trim());
              if (value != null && value >= 1 && value <= 180) {
                Navigator.pop(dialogContext, value);
              }
            },
            child: const Text('Set'),
          ),
        ],
      ),
    );
    controller.dispose();
    if (minutes != null) {
      await _selectPreset(minutes);
    }
  }

  Future<void> _deleteSession(FocusSession session) async {
    final id = session.id;
    if (id == null) return;
    await DatabaseHelper.instance.deleteFocusSession(id);
    await _loadStats();
    if (!mounted) return;
    _showToast('Session removed');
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

  String _formatClock(int totalSec) {
    final safe = totalSec < 0 ? 0 : totalSec;
    final hours = safe ~/ 3600;
    final minutes = (safe % 3600) ~/ 60;
    final seconds = safe % 60;
    final mm = minutes.toString().padLeft(2, '0');
    final ss = seconds.toString().padLeft(2, '0');
    if (hours > 0) {
      return '$hours:$mm:$ss';
    }
    return '$mm:$ss';
  }

  String _formatDurationShort(int totalSec) {
    final safe = totalSec < 0 ? 0 : totalSec;
    final hours = safe ~/ 3600;
    final minutes = (safe % 3600) ~/ 60;
    final seconds = safe % 60;
    if (hours > 0) return '${hours}h ${minutes}m';
    if (minutes > 0) return '${minutes}m';
    return '${seconds}s';
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final displayedSeconds = _mode == 'timer'
        ? (_targetSeconds - _displayElapsed)
        : _displayElapsed;
    final double ringProgress = _mode == 'timer'
        ? ((_targetSeconds - _displayElapsed) / _targetSeconds)
            .clamp(0.0, 1.0)
        : ((_displayElapsed % 3600) / 3600.0).clamp(0.0, 1.0);

    final activeColor = _isRunning
        ? const Color(0xFF16A34A)
        : theme.colorScheme.primary;

    int maxDailySec = 1;
    for (final day in _last7Days) {
      if (day.seconds > maxDailySec) maxDailySec = day.seconds;
    }

    return Scaffold(
      appBar: AppBar(
        title: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(
              'Focus Hours',
              style: TextStyle(fontWeight: FontWeight.w700),
            ),
            Text(
              'Today: ${_formatDurationShort(_todayTotalSec)} studied',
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
              onRefresh: _loadStats,
              child: ListView(
                padding: const EdgeInsets.fromLTRB(16, 8, 16, 28),
                children: [
                  // Mode Switcher
                  SegmentedButton<String>(
                    segments: const [
                      ButtonSegment<String>(
                        value: 'timer',
                        icon: Icon(Icons.hourglass_bottom_rounded),
                        label: Text('Timer'),
                      ),
                      ButtonSegment<String>(
                        value: 'stopwatch',
                        icon: Icon(Icons.timer_outlined),
                        label: Text('Stopwatch'),
                      ),
                    ],
                    selected: <String>{_mode},
                    onSelectionChanged: (Set<String> selected) {
                      if (selected.isNotEmpty) {
                        _switchMode(selected.first);
                      }
                    },
                  ),
                  const SizedBox(height: 14),

                  // Main Timer / Stopwatch Card
                  Card(
                    child: Padding(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 16,
                        vertical: 22,
                      ),
                      child: Column(
                        children: [
                          SizedBox(
                            width: 210,
                            height: 210,
                            child: Stack(
                              alignment: Alignment.center,
                              children: [
                                SizedBox(
                                  width: 204,
                                  height: 204,
                                  child: CircularProgressIndicator(
                                    value: ringProgress,
                                    strokeWidth: 12,
                                    strokeCap: StrokeCap.round,
                                    backgroundColor:
                                        activeColor.withOpacity(0.14),
                                    valueColor: AlwaysStoppedAnimation<Color>(
                                      activeColor,
                                    ),
                                  ),
                                ),
                                Column(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    Text(
                                      _formatClock(displayedSeconds),
                                      style: theme.textTheme.displaySmall
                                          ?.copyWith(
                                        fontWeight: FontWeight.w700,
                                        letterSpacing: 1.0,
                                      ),
                                    ),
                                    const SizedBox(height: 4),
                                    Text(
                                      _isRunning
                                          ? 'Focusing...'
                                          : (_displayElapsed > 0
                                              ? 'Paused'
                                              : (_mode == 'timer'
                                                  ? '${_targetSeconds ~/ 60} min target'
                                                  : 'Ready to start')),
                                      style: theme.textTheme.bodySmall
                                          ?.copyWith(
                                        color: activeColor,
                                        fontWeight: FontWeight.w600,
                                      ),
                                    ),
                                  ],
                                ),
                              ],
                            ),
                          ),
                          if (_mode == 'timer') ...[
                            const SizedBox(height: 16),
                            Wrap(
                              spacing: 6,
                              runSpacing: 6,
                              alignment: WrapAlignment.center,
                              children: [
                                ..._presetMinutes.map((m) {
                                  return ChoiceChip(
                                    label: Text('${m}m'),
                                    selected: _targetSeconds == m * 60,
                                    visualDensity: VisualDensity.compact,
                                    onSelected: (_) => _selectPreset(m),
                                  );
                                }),
                                ActionChip(
                                  label: const Text('Custom'),
                                  visualDensity: VisualDensity.compact,
                                  onPressed: _openCustomMinutesDialog,
                                ),
                              ],
                            ),
                          ],
                          const SizedBox(height: 18),
                          Row(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              OutlinedButton.icon(
                                onPressed: (_isRunning || _displayElapsed > 0)
                                    ? _reset
                                    : null,
                                icon: const Icon(Icons.refresh_rounded, size: 18),
                                label: const Text('Reset'),
                              ),
                              const SizedBox(width: 10),
                              FilledButton.icon(
                                style: FilledButton.styleFrom(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 22,
                                    vertical: 12,
                                  ),
                                ),
                                onPressed: _toggleStartPause,
                                icon: Icon(
                                  _isRunning
                                      ? Icons.pause_rounded
                                      : Icons.play_arrow_rounded,
                                ),
                                label: Text(_isRunning ? 'Pause' : 'Start'),
                              ),
                              const SizedBox(width: 10),
                              FilledButton.tonalIcon(
                                onPressed: _displayElapsed >= 10
                                    ? _saveCurrentSession
                                    : null,
                                icon: const Icon(Icons.save_outlined, size: 18),
                                label: const Text('Save'),
                              ),
                            ],
                          ),
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(height: 12),

                  // Totals Strip: Today | 7 Days | All Time
                  Row(
                    children: [
                      Expanded(
                        child: _FocusStatCard(
                          label: 'Today',
                          value: _formatDurationShort(_todayTotalSec),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: _FocusStatCard(
                          label: 'Last 7d',
                          value: _formatDurationShort(_weekTotalSec),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: _FocusStatCard(
                          label: 'All Time',
                          value: _formatDurationShort(_allTimeSec),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),

                  // Lightweight Animated 7-Day Bar Chart
                  Card(
                    child: Padding(
                      padding: const EdgeInsets.all(16),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'Last 7 Days',
                            style: theme.textTheme.titleSmall?.copyWith(
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                          const SizedBox(height: 14),
                          SizedBox(
                            height: 112,
                            child: Row(
                              crossAxisAlignment: CrossAxisAlignment.end,
                              children: _last7Days.map((day) {
                                final ratio = day.seconds == 0
                                    ? 0.0
                                    : (day.seconds / maxDailySec)
                                        .clamp(0.08, 1.0);
                                final mins = day.seconds ~/ 60;
                                return Expanded(
                                  child: Column(
                                    mainAxisAlignment: MainAxisAlignment.end,
                                    children: [
                                      Text(
                                        mins > 0 ? '${mins}m' : '',
                                        style:
                                            theme.textTheme.labelSmall?.copyWith(
                                          fontSize: 10,
                                          color: theme
                                              .colorScheme.onSurfaceVariant,
                                        ),
                                      ),
                                      const SizedBox(height: 4),
                                      TweenAnimationBuilder<double>(
                                        tween: Tween<double>(
                                          begin: 0,
                                          end: ratio,
                                        ),
                                        duration:
                                            const Duration(milliseconds: 550),
                                        curve: Curves.easeOutCubic,
                                        builder: (context, value, child) {
                                          return Container(
                                            height: 68 * value + 4,
                                            width: 18,
                                            decoration: BoxDecoration(
                                              color: day.seconds > 0
                                                  ? theme.colorScheme.primary
                                                  : theme.colorScheme
                                                      .outlineVariant
                                                      .withOpacity(0.4),
                                              borderRadius:
                                                  BorderRadius.circular(8),
                                            ),
                                          );
                                        },
                                      ),
                                      const SizedBox(height: 6),
                                      Text(
                                        day.shortLabel,
                                        style:
                                            theme.textTheme.labelSmall?.copyWith(
                                          fontWeight: FontWeight.w700,
                                        ),
                                      ),
                                    ],
                                  ),
                                );
                              }).toList(),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(height: 12),

                  // Today's Saved Sessions
                  Text(
                    'Today\'s Sessions (${_todaySessions.length})',
                    style: theme.textTheme.titleSmall?.copyWith(
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  const SizedBox(height: 8),
                  if (_todaySessions.isEmpty)
                    Card(
                      child: Padding(
                        padding: const EdgeInsets.all(16),
                        child: Text(
                          'Start the timer or stopwatch and tap Save (or finish a countdown) to log your study hours.',
                          style: theme.textTheme.bodySmall?.copyWith(
                            color: theme.colorScheme.onSurfaceVariant,
                          ),
                        ),
                      ),
                    )
                  else
                    ..._todaySessions.map((session) {
                      final isTimer = session.mode == 'timer';
                      return Card(
                        margin: const EdgeInsets.only(bottom: 8),
                        child: ListTile(
                          leading: Icon(
                            isTimer
                                ? Icons.hourglass_bottom_rounded
                                : Icons.timer_outlined,
                            color: theme.colorScheme.primary,
                          ),
                          title: Text(
                            _formatDurationShort(session.durationSeconds),
                            style: const TextStyle(fontWeight: FontWeight.w700),
                          ),
                          subtitle: Text(
                            isTimer ? 'Timer Session' : 'Stopwatch Session',
                          ),
                          trailing: IconButton(
                            tooltip: 'Delete session',
                            onPressed: () => _deleteSession(session),
                            icon: const Icon(
                              Icons.delete_outline_rounded,
                              size: 19,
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

class _FocusStatCard extends StatelessWidget {
  final String label;
  final String value;

  const _FocusStatCard({required this.label, required this.value});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Card(
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 8),
        child: Column(
          children: [
            Text(
              value,
              style: theme.textTheme.titleMedium?.copyWith(
                fontWeight: FontWeight.w700,
              ),
            ),
            const SizedBox(height: 2),
            Text(
              label,
              style: theme.textTheme.labelSmall?.copyWith(
                color: theme.colorScheme.onSurfaceVariant,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
