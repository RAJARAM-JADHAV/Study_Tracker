import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../db/database_helper.dart';
import '../models/study_models.dart';
import '../services/notification_service.dart';
import '../widgets/circular_gauge.dart';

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

DateTime _dateOnly(DateTime d) => DateTime(d.year, d.month, d.day);

DateTime? _parseIsoDate(String iso) {
  final parts = iso.split('-');
  if (parts.length != 3) return null;
  final y = int.tryParse(parts[0]);
  final m = int.tryParse(parts[1]);
  final d = int.tryParse(parts[2]);
  if (y == null || m == null || d == null) return null;
  return DateTime(y, m, d);
}

class TasksScreen extends StatefulWidget {
  final VoidCallback onOpenSettings;

  const TasksScreen({super.key, required this.onOpenSettings});

  @override
  State<TasksScreen> createState() => _TasksScreenState();
}

class _TasksScreenState extends State<TasksScreen> {
  List<TaskItem> _tasks = [];
  String _filter = 'all'; // 'all', 'pending', 'assignment', 'task', 'done'
  int _reminderDays = 3;
  bool _notificationsEnabled = true;
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    _loadData();
  }

  Future<void> _loadData() async {
    final tasks = await DatabaseHelper.instance.getAllTasks();
    final days = await NotificationService.instance.getReminderDays();
    final enabled = await NotificationService.instance.areNotificationsEnabled();
    if (!mounted) return;
    setState(() {
      _tasks = tasks;
      _reminderDays = days;
      _notificationsEnabled = enabled;
      _loading = false;
    });
  }

  int get _pendingCount {
    int count = 0;
    for (final t in _tasks) {
      if (t.status != 'done') count++;
    }
    return count;
  }

  int get _doneCount => _tasks.length - _pendingCount;

  int get _overdueCount {
    final today = _dateOnly(DateTime.now());
    int count = 0;
    for (final t in _tasks) {
      if (t.status == 'done') continue;
      final due = _parseIsoDate(t.date);
      if (due != null && due.isBefore(today)) count++;
    }
    return count;
  }

  int get _dueSoonCount {
    final today = _dateOnly(DateTime.now());
    int count = 0;
    for (final t in _tasks) {
      if (t.status == 'done') continue;
      final due = _parseIsoDate(t.date);
      if (due == null) continue;
      final diff = due.difference(today).inDays;
      if (diff >= 0 && diff <= _reminderDays) count++;
    }
    return count;
  }

  double get _completionPercent =>
      _tasks.isEmpty ? 0.0 : (_doneCount / _tasks.length) * 100.0;

  List<TaskItem> get _filteredTasks {
    final result = <TaskItem>[];
    for (final t in _tasks) {
      if (_filter == 'pending' && t.status == 'done') continue;
      if (_filter == 'done' && t.status != 'done') continue;
      if (_filter == 'assignment' && t.type != 'assignment') continue;
      if (_filter == 'task' && t.type != 'task') continue;
      result.add(t);
    }
    return result;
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

  Future<void> _toggleTaskDone(TaskItem task) async {
    final id = task.id;
    if (id == null) return;
    final nextStatus = task.status == 'done' ? 'process' : 'done';
    await DatabaseHelper.instance.toggleTaskStatus(id, nextStatus);

    final updated = TaskItem(
      id: id,
      title: task.title,
      type: task.type,
      subjectCode: task.subjectCode,
      date: task.date,
      startTime: task.startTime,
      endTime: task.endTime,
      status: nextStatus,
    );

    if (nextStatus == 'done') {
      await NotificationService.instance.cancelTaskReminders(id);
    } else {
      await NotificationService.instance.scheduleTaskReminders(updated);
    }

    await _loadData();
    if (!mounted) return;
    _showToast(
      nextStatus == 'done' ? 'Marked as submitted/done!' : 'Moved back to pending',
    );
  }

  Future<void> _deleteTask(TaskItem task) async {
    final id = task.id;
    if (id == null) return;
    await NotificationService.instance.cancelTaskReminders(id);
    await DatabaseHelper.instance.deleteTask(id);
    await _loadData();
    if (!mounted) return;
    _showToast('Deleted');
  }

  Future<void> _openTaskForm({TaskItem? editing}) async {
    final subjects = await DatabaseHelper.instance.getSubjectNamesForPicker();
    if (!mounted) return;

    final result = await showModalBottomSheet<String>(
      context: context,
      isScrollControlled: true,
      builder: (_) => _TaskFormSheet(
        editingTask: editing,
        reminderDays: _reminderDays,
        notificationsEnabled: _notificationsEnabled,
        subjectSuggestions: subjects,
      ),
    );

    if (result == 'saved') {
      await _loadData();
      if (!mounted) return;
      _showToast(editing == null ? 'Added & reminder set' : 'Updated');
    } else if (result == 'deleted') {
      await _loadData();
      if (!mounted) return;
      _showToast('Deleted');
    }
  }

  Future<void> _openReminderSettings() async {
    await showModalBottomSheet<void>(
      context: context,
      builder: (_) => _ReminderSettingsSheet(
        initialDays: _reminderDays,
        initialEnabled: _notificationsEnabled,
        allTasks: _tasks,
      ),
    );
    await _loadData();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final items = _filteredTasks;

    return Scaffold(
      appBar: AppBar(
        title: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(
              'Tasks & Assignments',
              style: TextStyle(fontWeight: FontWeight.w700),
            ),
            Text(
              '$_pendingCount pending • ${_notificationsEnabled ? '${_reminderDays}d alert ON' : 'Alerts OFF'}',
              style: theme.textTheme.bodySmall?.copyWith(
                color: theme.colorScheme.onSurfaceVariant,
              ),
            ),
          ],
        ),
        actions: [
          IconButton(
            tooltip: 'Reminder Settings',
            onPressed: _openReminderSettings,
            icon: Icon(
              _notificationsEnabled
                  ? Icons.notifications_active_outlined
                  : Icons.notifications_off_outlined,
            ),
          ),
          IconButton(
            tooltip: 'Settings',
            onPressed: widget.onOpenSettings,
            icon: const Icon(Icons.settings_outlined),
          ),
        ],
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => _openTaskForm(),
        icon: const Icon(Icons.add_rounded),
        label: const Text('Add'),
      ),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : RefreshIndicator(
              onRefresh: _loadData,
              child: ListView(
                padding: const EdgeInsets.fromLTRB(16, 8, 16, 92),
                children: [
                  // Summary Card
                  Card(
                    child: Padding(
                      padding: const EdgeInsets.all(16),
                      child: Row(
                        children: [
                          CircularGauge(
                            percentage: _completionPercent,
                            size: 64,
                            strokeWidth: 6.5,
                            color: _overdueCount > 0
                                ? const Color(0xFFDC2626)
                                : theme.colorScheme.primary,
                          ),
                          const SizedBox(width: 16),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  '$_doneCount / ${_tasks.length} Completed',
                                  style: theme.textTheme.titleSmall?.copyWith(
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                                const SizedBox(height: 6),
                                Wrap(
                                  spacing: 6,
                                  runSpacing: 6,
                                  children: [
                                    _MiniPill(
                                      label: 'Due soon: $_dueSoonCount',
                                      color: const Color(0xFFD97706),
                                    ),
                                    if (_overdueCount > 0)
                                      _MiniPill(
                                        label: 'Overdue: $_overdueCount',
                                        color: const Color(0xFFDC2626),
                                      ),
                                  ],
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(height: 12),

                  // Filter Chips
                  SizedBox(
                    height: 38,
                    child: ListView(
                      scrollDirection: Axis.horizontal,
                      children: [
                        _buildFilterChip('All', 'all'),
                        const SizedBox(width: 6),
                        _buildFilterChip('Pending', 'pending'),
                        const SizedBox(width: 6),
                        _buildFilterChip('Assignments', 'assignment'),
                        const SizedBox(width: 6),
                        _buildFilterChip('Tasks', 'task'),
                        const SizedBox(width: 6),
                        _buildFilterChip('Done', 'done'),
                      ],
                    ),
                  ),
                  const SizedBox(height: 12),

                  if (items.isEmpty)
                    Card(
                      child: Padding(
                        padding: const EdgeInsets.all(22),
                        child: Column(
                          children: [
                            Icon(
                              Icons.task_alt_rounded,
                              size: 42,
                              color: theme.colorScheme.primary,
                            ),
                            const SizedBox(height: 10),
                            Text(
                              _tasks.isEmpty
                                  ? 'No tasks or assignments yet'
                                  : 'Nothing matches this filter',
                              style: theme.textTheme.titleSmall?.copyWith(
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                            const SizedBox(height: 4),
                            Text(
                              _tasks.isEmpty
                                  ? 'Tap + Add to save deadlines and get automatic $_reminderDays-day offline reminders.'
                                  : 'Switch filters above to see your other items.',
                              style: theme.textTheme.bodySmall?.copyWith(
                                color: theme.colorScheme.onSurfaceVariant,
                              ),
                              textAlign: TextAlign.center,
                            ),
                          ],
                        ),
                      ),
                    )
                  else
                    ...items.map((task) {
                      return _TaskCard(
                        task: task,
                        reminderDays: _reminderDays,
                        onToggleDone: () => _toggleTaskDone(task),
                        onTapEdit: () => _openTaskForm(editing: task),
                        onDelete: () => _deleteTask(task),
                      );
                    }),
                ],
              ),
            ),
    );
  }

  Widget _buildFilterChip(String label, String value) {
    return ChoiceChip(
      label: Text(label),
      selected: _filter == value,
      onSelected: (_) {
        setState(() {
          _filter = value;
        });
      },
    );
  }
}

class _TaskCard extends StatelessWidget {
  final TaskItem task;
  final int reminderDays;
  final VoidCallback onToggleDone;
  final VoidCallback onTapEdit;
  final VoidCallback onDelete;

  const _TaskCard({
    required this.task,
    required this.reminderDays,
    required this.onToggleDone,
    required this.onTapEdit,
    required this.onDelete,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isDone = task.status == 'done';
    final isAssignment = task.type == 'assignment';
    final due = _parseIsoDate(task.date);
    final today = _dateOnly(DateTime.now());

    String badgeText = '';
    Color badgeColor = const Color(0xFF64748B);
    if (isDone) {
      badgeText = 'Done';
      badgeColor = const Color(0xFF16A34A);
    } else if (due != null) {
      final diff = due.difference(today).inDays;
      if (diff < 0) {
        badgeText = 'Overdue ${-diff}d';
        badgeColor = const Color(0xFFDC2626);
      } else if (diff == 0) {
        badgeText = 'Due Today';
        badgeColor = const Color(0xFFDC2626);
      } else if (diff == 1) {
        badgeText = 'Tomorrow';
        badgeColor = const Color(0xFFD97706);
      } else if (diff <= reminderDays) {
        badgeText = 'In ${diff}d';
        badgeColor = const Color(0xFFD97706);
      } else {
        badgeText = 'In ${diff}d';
        badgeColor = theme.colorScheme.primary;
      }
    }

    final formattedDate =
        due != null ? DateFormat('EEE, d MMM').format(due) : task.date;
    final hasStart = task.startTime != null && task.startTime!.isNotEmpty;
    final hasEnd = task.endTime != null && task.endTime!.isNotEmpty;
    final timeRange = hasStart
        ? (hasEnd
            ? ' • ${_formatDisplayTime(task.startTime!)}–${_formatDisplayTime(task.endTime!)}'
            : ' • ${_formatDisplayTime(task.startTime!)}')
        : '';

    return Card(
      margin: const EdgeInsets.only(bottom: 10),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTapEdit,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(10, 12, 6, 12),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              IconButton(
                tooltip: isDone ? 'Mark pending' : 'Mark done',
                onPressed: onToggleDone,
                icon: Icon(
                  isDone
                      ? Icons.check_circle_rounded
                      : Icons.radio_button_unchecked_rounded,
                  color: isDone
                      ? const Color(0xFF16A34A)
                      : theme.colorScheme.onSurfaceVariant,
                ),
              ),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Wrap(
                      spacing: 6,
                      runSpacing: 4,
                      crossAxisAlignment: WrapCrossAlignment.center,
                      children: [
                        _MiniPill(
                          label: isAssignment ? 'ASSIGNMENT' : 'TASK',
                          color: isAssignment
                              ? const Color(0xFF7C3AED)
                              : theme.colorScheme.primary,
                        ),
                        if (badgeText.isNotEmpty)
                          _MiniPill(label: badgeText, color: badgeColor),
                      ],
                    ),
                    const SizedBox(height: 6),
                    Text(
                      task.title,
                      style: theme.textTheme.titleSmall?.copyWith(
                        fontWeight: FontWeight.w700,
                        decoration: isDone
                            ? TextDecoration.lineThrough
                            : TextDecoration.none,
                        color: isDone
                            ? theme.colorScheme.onSurfaceVariant
                            : theme.colorScheme.onSurface,
                      ),
                    ),
                    const SizedBox(height: 3),
                    Text(
                      '$formattedDate$timeRange',
                      style: theme.textTheme.bodySmall?.copyWith(
                        color: theme.colorScheme.onSurfaceVariant,
                      ),
                    ),
                    if (task.subjectCode != null &&
                        task.subjectCode!.trim().isNotEmpty)
                      Padding(
                        padding: const EdgeInsets.only(top: 3),
                        child: Text(
                          task.subjectCode!.trim(),
                          style: theme.textTheme.labelSmall?.copyWith(
                            color: theme.colorScheme.primary,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ),
                  ],
                ),
              ),
              IconButton(
                tooltip: 'Delete',
                visualDensity: VisualDensity.compact,
                onPressed: onDelete,
                icon: Icon(
                  Icons.delete_outline_rounded,
                  size: 19,
                  color: theme.colorScheme.onSurfaceVariant,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _MiniPill extends StatelessWidget {
  final String label;
  final Color color;

  const _MiniPill({required this.label, required this.color});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
      decoration: BoxDecoration(
        color: color.withOpacity(0.13),
        borderRadius: BorderRadius.circular(10),
      ),
      child: Text(
        label,
        style: TextStyle(
          fontSize: 10.5,
          fontWeight: FontWeight.w700,
          color: color,
        ),
      ),
    );
  }
}

class _ReminderSettingsSheet extends StatefulWidget {
  final int initialDays;
  final bool initialEnabled;
  final List<TaskItem> allTasks;

  const _ReminderSettingsSheet({
    required this.initialDays,
    required this.initialEnabled,
    required this.allTasks,
  });

  @override
  State<_ReminderSettingsSheet> createState() => _ReminderSettingsSheetState();
}

class _ReminderSettingsSheetState extends State<_ReminderSettingsSheet> {
  late int _days;
  late bool _enabled;
  bool _saving = false;

  @override
  void initState() {
    super.initState();
    _days = widget.initialDays;
    _enabled = widget.initialEnabled;
  }

  Future<void> _saveSettings() async {
    if (_saving) return;
    setState(() {
      _saving = true;
    });

    if (_enabled) {
      await NotificationService.instance.requestPermission();
    }
    await NotificationService.instance.setNotificationsEnabled(_enabled);
    await NotificationService.instance.setReminderDays(_days);
    await NotificationService.instance.rescheduleAllTasks(widget.allTasks);

    if (!mounted) return;
    Navigator.of(context).pop();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return SafeArea(
      child: Padding(
        padding: const EdgeInsets.all(20),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              'Deadline Reminders',
              style: theme.textTheme.titleMedium?.copyWith(
                fontWeight: FontWeight.w700,
              ),
            ),
            const SizedBox(height: 4),
            Text(
              'Get an offline notification before assignments & tasks are due, plus a morning alert on the due date.',
              style: theme.textTheme.bodySmall?.copyWith(
                color: theme.colorScheme.onSurfaceVariant,
              ),
            ),
            const SizedBox(height: 12),
            SwitchListTile(
              contentPadding: EdgeInsets.zero,
              title: const Text('Enable offline reminders'),
              value: _enabled,
              onChanged: (value) {
                setState(() {
                  _enabled = value;
                });
              },
            ),
            const SizedBox(height: 8),
            Text(
              'Remind me how many days before?',
              style: theme.textTheme.labelLarge?.copyWith(
                fontWeight: FontWeight.w600,
              ),
            ),
            const SizedBox(height: 8),
            Wrap(
              spacing: 8,
              children: [1, 2, 3, 4, 5].map((day) {
                return ChoiceChip(
                  label: Text('$day day${day == 1 ? '' : 's'}'),
                  selected: _days == day,
                  onSelected: _enabled
                      ? (_) {
                          setState(() {
                            _days = day;
                          });
                        }
                      : null,
                );
              }).toList(),
            ),
            const SizedBox(height: 16),
            Row(
              children: [
                Expanded(
                  child: OutlinedButton.icon(
                    onPressed: () async {
                      await NotificationService.instance.showTestNotification();
                      if (!mounted) return;
                      ScaffoldMessenger.of(context).showSnackBar(
                        const SnackBar(
                          content: Text('Test reminder sent! Check notifications.'),
                          behavior: SnackBarBehavior.floating,
                        ),
                      );
                    },
                    icon: const Icon(Icons.notifications_outlined, size: 18),
                    label: const Text('Test Alert'),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: FilledButton.icon(
                    onPressed: _saving ? null : _saveSettings,
                    icon: const Icon(Icons.check_rounded, size: 18),
                    label: const Text('Save'),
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

class _TaskFormSheet extends StatefulWidget {
  final TaskItem? editingTask;
  final int reminderDays;
  final bool notificationsEnabled;
  final List<String> subjectSuggestions;

  const _TaskFormSheet({
    this.editingTask,
    required this.reminderDays,
    required this.notificationsEnabled,
    required this.subjectSuggestions,
  });

  @override
  State<_TaskFormSheet> createState() => _TaskFormSheetState();
}

class _TaskFormSheetState extends State<_TaskFormSheet> {
  final _formKey = GlobalKey<FormState>();
  late final TextEditingController _titleController;
  late final TextEditingController _subjectController;
  late String _type;
  late DateTime _selectedDate;
  TimeOfDay? _startTime;
  TimeOfDay? _endTime;
  String? _timeError;
  bool _saving = false;

  @override
  void initState() {
    super.initState();
    final edit = widget.editingTask;
    _titleController = TextEditingController(text: edit?.title ?? '');
    _subjectController = TextEditingController(text: edit?.subjectCode ?? '');
    _type = edit?.type ?? 'assignment';
    final parsed = edit != null ? _parseIsoDate(edit.date) : null;
    _selectedDate = parsed ?? _dateOnly(DateTime.now().add(const Duration(days: 3)));
    _startTime = _parseTime(edit?.startTime);
    _endTime = _parseTime(edit?.endTime);
  }

  TimeOfDay? _parseTime(String? hhmm) {
    if (hhmm == null || hhmm.isEmpty) return null;
    final parts = hhmm.split(':');
    if (parts.length != 2) return null;
    final h = int.tryParse(parts[0]);
    final m = int.tryParse(parts[1]);
    if (h == null || m == null) return null;
    return TimeOfDay(hour: h, minute: m);
  }

  String _toHhMm(TimeOfDay t) {
    return '${t.hour.toString().padLeft(2, '0')}:${t.minute.toString().padLeft(2, '0')}';
  }

  @override
  void dispose() {
    _titleController.dispose();
    _subjectController.dispose();
    super.dispose();
  }

  Future<void> _pickDate() async {
    final first = DateTime(2024, 1, 1);
    final last = DateTime(2035, 12, 31);
    var init = _selectedDate;
    if (init.isBefore(first)) init = first;
    if (init.isAfter(last)) init = last;

    final picked = await showDatePicker(
      context: context,
      initialDate: init,
      firstDate: first,
      lastDate: last,
    );
    if (picked == null) return;
    setState(() {
      _selectedDate = _dateOnly(picked);
    });
  }

  Future<void> _pickTime(bool isStart) async {
    final picked = await showTimePicker(
      context: context,
      initialTime: (isStart ? _startTime : _endTime) ??
          const TimeOfDay(hour: 10, minute: 0),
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

  String get _reminderPreviewText {
    if (!widget.notificationsEnabled) {
      return 'Offline reminders are currently OFF (tap the Bell icon to enable).';
    }
    final reminderDate = DateTime(
      _selectedDate.year,
      _selectedDate.month,
      _selectedDate.day - widget.reminderDays,
      9,
      0,
    );
    final dueMorning = DateTime(
      _selectedDate.year,
      _selectedDate.month,
      _selectedDate.day,
      8,
      0,
    );
    final now = DateTime.now();
    if (reminderDate.isAfter(now)) {
      return 'Alert set for ${DateFormat('EEE, d MMM').format(reminderDate)} at 9:00 AM (${widget.reminderDays}d before).';
    }
    if (dueMorning.isAfter(now)) {
      return 'Alert set for due morning (${DateFormat('EEE, d MMM').format(dueMorning)} at 8:00 AM).';
    }
    return 'Due date has already passed or started — no future alert scheduled.';
  }

  Future<void> _save() async {
    if (!_formKey.currentState!.validate() || _saving) return;

    if (_startTime != null && _endTime != null) {
      final sMin = _startTime!.hour * 60 + _startTime!.minute;
      final eMin = _endTime!.hour * 60 + _endTime!.minute;
      if (eMin <= sMin) {
        setState(() {
          _timeError = 'End time must be after start time';
        });
        return;
      }
    }

    setState(() {
      _saving = true;
    });

    final isoDate = DateFormat('yyyy-MM-dd').format(_selectedDate);
    final subject = _subjectController.text.trim();
    final edit = widget.editingTask;

    if (edit != null && edit.id != null) {
      final updated = TaskItem(
        id: edit.id,
        title: _titleController.text.trim(),
        type: _type,
        subjectCode: subject.isEmpty ? null : subject,
        date: isoDate,
        startTime: _startTime != null ? _toHhMm(_startTime!) : null,
        endTime: _endTime != null ? _toHhMm(_endTime!) : null,
        status: edit.status,
      );
      await DatabaseHelper.instance.updateTask(updated);
      await NotificationService.instance.scheduleTaskReminders(updated);
    } else {
      final newItem = TaskItem(
        title: _titleController.text.trim(),
        type: _type,
        subjectCode: subject.isEmpty ? null : subject,
        date: isoDate,
        startTime: _startTime != null ? _toHhMm(_startTime!) : null,
        endTime: _endTime != null ? _toHhMm(_endTime!) : null,
        status: 'process',
      );
      final insertedId = await DatabaseHelper.instance.insertTask(newItem);
      final savedWithId = TaskItem(
        id: insertedId,
        title: newItem.title,
        type: newItem.type,
        subjectCode: newItem.subjectCode,
        date: newItem.date,
        startTime: newItem.startTime,
        endTime: newItem.endTime,
        status: 'process',
      );
      await NotificationService.instance.requestPermission();
      await NotificationService.instance.scheduleTaskReminders(savedWithId);
    }

    if (!mounted) return;
    Navigator.of(context).pop('saved');
  }

  Future<void> _delete() async {
    final id = widget.editingTask?.id;
    if (id == null || _saving) return;
    setState(() {
      _saving = true;
    });
    await NotificationService.instance.cancelTaskReminders(id);
    await DatabaseHelper.instance.deleteTask(id);
    if (!mounted) return;
    Navigator.of(context).pop('deleted');
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final bottomInset = MediaQuery.of(context).viewInsets.bottom;
    final today = _dateOnly(DateTime.now());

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
                widget.editingTask != null
                    ? 'Edit Task / Assignment'
                    : 'Add Task / Assignment',
                style: theme.textTheme.titleMedium?.copyWith(
                  fontWeight: FontWeight.w700,
                ),
              ),
              const SizedBox(height: 12),

              // Type Toggle: Assignment / Task
              Row(
                children: [
                  ChoiceChip(
                    label: const Text('Assignment'),
                    selected: _type == 'assignment',
                    onSelected: (_) {
                      setState(() {
                        _type = 'assignment';
                      });
                    },
                  ),
                  const SizedBox(width: 8),
                  ChoiceChip(
                    label: const Text('Task'),
                    selected: _type == 'task',
                    onSelected: (_) {
                      setState(() {
                        _type = 'task';
                      });
                    },
                  ),
                ],
              ),
              const SizedBox(height: 12),

              TextFormField(
                controller: _titleController,
                textCapitalization: TextCapitalization.sentences,
                decoration: InputDecoration(
                  labelText: _type == 'assignment'
                      ? 'Assignment Title'
                      : 'Task Title',
                  hintText: _type == 'assignment'
                      ? 'e.g., Maths Tutorial Sheet 3'
                      : 'e.g., Revise Module 2 notes',
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(12),
                  ),
                ),
                validator: (v) =>
                    (v == null || v.trim().isEmpty) ? 'Enter a title' : null,
              ),
              const SizedBox(height: 10),

              TextFormField(
                controller: _subjectController,
                textCapitalization: TextCapitalization.words,
                decoration: InputDecoration(
                  labelText: 'Subject (optional)',
                  hintText: 'Pick a chip below or type name',
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(12),
                  ),
                ),
              ),
              if (widget.subjectSuggestions.isNotEmpty) ...[
                const SizedBox(height: 8),
                Wrap(
                  spacing: 6,
                  runSpacing: 6,
                  children: widget.subjectSuggestions.take(8).map((sub) {
                    return ActionChip(
                      label: Text(sub),
                      onPressed: () {
                        setState(() {
                          _subjectController.text = sub;
                        });
                      },
                    );
                  }).toList(),
                ),
              ],
              const SizedBox(height: 12),

              // Due Date Quick Picks + Date Picker
              Text(
                'Due Date',
                style: theme.textTheme.labelMedium?.copyWith(
                  fontWeight: FontWeight.w600,
                ),
              ),
              const SizedBox(height: 6),
              Wrap(
                spacing: 6,
                runSpacing: 6,
                children: [
                  ActionChip(
                    label: const Text('Today'),
                    onPressed: () => setState(() => _selectedDate = today),
                  ),
                  ActionChip(
                    label: const Text('Tomorrow'),
                    onPressed: () => setState(
                      () => _selectedDate = today.add(const Duration(days: 1)),
                    ),
                  ),
                  ActionChip(
                    label: const Text('+3 days'),
                    onPressed: () => setState(
                      () => _selectedDate = today.add(const Duration(days: 3)),
                    ),
                  ),
                  ActionChip(
                    label: const Text('+7 days'),
                    onPressed: () => setState(
                      () => _selectedDate = today.add(const Duration(days: 7)),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 8),
              OutlinedButton.icon(
                onPressed: _pickDate,
                icon: const Icon(Icons.calendar_today_outlined, size: 18),
                label: Text(DateFormat('EEEE, d MMM yyyy').format(_selectedDate)),
              ),
              const SizedBox(height: 10),

              // Optional Start / End Time
              Row(
                children: [
                  Expanded(
                    child: OutlinedButton.icon(
                      onPressed: () => _pickTime(true),
                      icon: const Icon(Icons.access_time_rounded, size: 17),
                      label: Text(
                        _startTime == null
                            ? 'Start (opt)'
                            : _formatDisplayTime(_toHhMm(_startTime!)),
                      ),
                    ),
                  ),
                  if (_startTime != null)
                    IconButton(
                      visualDensity: VisualDensity.compact,
                      onPressed: () => setState(() => _startTime = null),
                      icon: const Icon(Icons.close_rounded, size: 18),
                    ),
                  const SizedBox(width: 6),
                  Expanded(
                    child: OutlinedButton.icon(
                      onPressed: () => _pickTime(false),
                      icon: const Icon(Icons.access_time_rounded, size: 17),
                      label: Text(
                        _endTime == null
                            ? 'End (opt)'
                            : _formatDisplayTime(_toHhMm(_endTime!)),
                      ),
                    ),
                  ),
                  if (_endTime != null)
                    IconButton(
                      visualDensity: VisualDensity.compact,
                      onPressed: () => setState(() => _endTime = null),
                      icon: const Icon(Icons.close_rounded, size: 18),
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
              const SizedBox(height: 10),

              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 12,
                  vertical: 8,
                ),
                decoration: BoxDecoration(
                  color: theme.colorScheme.primaryContainer.withOpacity(0.45),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Row(
                  children: [
                    Icon(
                      Icons.notifications_active_outlined,
                      size: 16,
                      color: theme.colorScheme.primary,
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        _reminderPreviewText,
                        style: theme.textTheme.bodySmall,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 16),

              Row(
                children: [
                  if (widget.editingTask != null) ...[
                    OutlinedButton.icon(
                      style: OutlinedButton.styleFrom(
                        foregroundColor: const Color(0xFFDC2626),
                      ),
                      onPressed: _saving ? null : _delete,
                      icon: const Icon(Icons.delete_outline_rounded, size: 18),
                      label: const Text('Delete'),
                    ),
                    const SizedBox(width: 10),
                  ],
                  Expanded(
                    child: FilledButton.icon(
                      onPressed: _saving ? null : _save,
                      icon: const Icon(Icons.check_rounded),
                      label: Text(
                        widget.editingTask != null ? 'Save Changes' : 'Save',
                      ),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}
