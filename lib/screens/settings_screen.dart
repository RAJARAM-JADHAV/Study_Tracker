import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:intl/intl.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../db/database_helper.dart';
import '../models/study_models.dart';
import '../services/import_export_service.dart';
import '../services/notification_service.dart';
import 'profile_setup_screen.dart';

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

class SettingsScreen extends StatefulWidget {
  final String userName;
  final String greetingPrefix;
  final int semester;
  final bool isDarkMode;
  final VoidCallback onToggleTheme;
  final void Function(String name, String prefix, int semester) onProfileUpdated;
  final VoidCallback onDataChanged;
  final void Function(
    String name,
    String prefix,
    int semester,
    bool isDarkMode,
  ) onRestoreApplied;
  final VoidCallback onAppReset;

  const SettingsScreen({
    super.key,
    required this.userName,
    required this.greetingPrefix,
    required this.semester,
    required this.isDarkMode,
    required this.onToggleTheme,
    required this.onProfileUpdated,
    required this.onDataChanged,
    required this.onRestoreApplied,
    required this.onAppReset,
  });

  @override
  State<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends State<SettingsScreen> {
  late String _userName;
  late String _greetingPrefix;
  late int _semester;
  late bool _isDarkMode;

  int _reminderDays = 3;
  bool _notificationsEnabled = true;
  DatabaseStats _stats = const DatabaseStats(
    activeLectures: 0,
    attendanceRecords: 0,
    monthlyReports: 0,
    syllabusTopics: 0,
    tasks: 0,
    focusSessions: 0,
  );
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    _userName = widget.userName;
    _greetingPrefix = widget.greetingPrefix;
    _semester = widget.semester;
    _isDarkMode = widget.isDarkMode;
    _loadSettingsData();
  }

  Future<void> _loadSettingsData() async {
    final days = await NotificationService.instance.getReminderDays();
    final enabled = await NotificationService.instance.areNotificationsEnabled();
    final stats = await DatabaseHelper.instance.getDatabaseStats();
    if (!mounted) return;
    setState(() {
      _reminderDays = days;
      _notificationsEnabled = enabled;
      _stats = stats;
      _loading = false;
    });
  }

  String get _displayName {
    final name = _userName.trim().isEmpty ? 'Student' : _userName.trim();
    final prefix = _greetingPrefix.trim();
    return prefix.isEmpty ? name : '$prefix $name';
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

  void _openEditProfile() {
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (BuildContext routeContext) => ProfileSetupScreen(
          isEditMode: true,
          initialName: _userName,
          initialPrefix: _greetingPrefix,
          initialSemester: _semester,
          onSaved: (String name, String prefix, int semester) {
            setState(() {
              _userName = name;
              _greetingPrefix = prefix;
              _semester = semester;
            });
            widget.onProfileUpdated(name, prefix, semester);
            if (routeContext.mounted && Navigator.of(routeContext).canPop()) {
              Navigator.of(routeContext).pop();
            }
          },
        ),
      ),
    );
  }

  void _handleToggleTheme() {
    setState(() {
      _isDarkMode = !_isDarkMode;
    });
    widget.onToggleTheme();
  }

  Future<void> _toggleNotifications(bool value) async {
    if (value) {
      await NotificationService.instance.requestPermission();
    }
    await NotificationService.instance.setNotificationsEnabled(value);
    final tasks = await DatabaseHelper.instance.getAllTasks();
    await NotificationService.instance.rescheduleAllTasks(tasks);
    if (!mounted) return;
    setState(() {
      _notificationsEnabled = value;
    });
    _showToast(value ? 'Offline reminders turned ON' : 'Offline reminders OFF');
  }

  Future<void> _changeReminderDays(int days) async {
    await NotificationService.instance.setReminderDays(days);
    final tasks = await DatabaseHelper.instance.getAllTasks();
    await NotificationService.instance.rescheduleAllTasks(tasks);
    if (!mounted) return;
    setState(() {
      _reminderDays = days;
    });
    _showToast('Alerts set to $days day${days == 1 ? '' : 's'} before deadline');
  }

  Future<void> _openCopyPromptSheet() async {
    final copied = await showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      builder: (_) => const _GeminiPromptBuilderSheet(),
    );
    if (copied == true && mounted) {
      _showToast('Prompt copied! Attach your timetable photo in Gemini & paste.');
    }
  }

  Future<void> _openImportJsonFlow() async {
    final parsed = await showModalBottomSheet<ParsedImportResult>(
      context: context,
      isScrollControlled: true,
      builder: (_) => const _JsonPasteSheet(
        title: 'Import Timetable or Backup JSON',
        subtitle:
            'Paste JSON from Gemini (weekly or exam timetable) or a saved Study Tracker backup. Handles nested layouts automatically.',
      ),
    );
    if (parsed == null || !parsed.isValid || !mounted) return;

    // If JSON contains multiple branches/divisions, let the student pick theirs
    TimetableList selectedWeekly = parsed.weeklySlots;
    ExamList selectedExams = parsed.examRows;
    ImportKind? resolvedKind = parsed.kind;

    if (parsed.needsGroupSelection) {
      final chosen = await showModalBottomSheet<ImportGroupOption>(
        context: context,
        isScrollControlled: true,
        builder: (_) => _GroupPickerSheet(options: parsed.groupOptions),
      );
      if (chosen == null || !mounted) return;
      selectedWeekly = chosen.weeklySlots;
      selectedExams = chosen.examRows;
      resolvedKind = chosen.examRows.isNotEmpty
          ? ImportKind.examTimetable
          : ImportKind.weeklyTimetable;
    }

    if (resolvedKind == ImportKind.weeklyTimetable) {
      final addedCount = await showModalBottomSheet<int>(
        context: context,
        isScrollControlled: true,
        builder: (_) => _WeeklyImportPreviewSheet(slots: selectedWeekly),
      );
      if (addedCount != null && mounted) {
        widget.onDataChanged();
        await _loadSettingsData();
        if (!mounted) return;
        _showToast('Imported $addedCount weekly lecture(s) safely!');
      }
      return;
    }

    if (resolvedKind == ImportKind.examTimetable) {
      final outcome = await showModalBottomSheet<ExamImportOutcome>(
        context: context,
        isScrollControlled: true,
        builder: (_) => _ExamImportPreviewSheet(exams: selectedExams),
      );
      if (outcome != null && mounted) {
        widget.onDataChanged();
        await _loadSettingsData();
        if (!mounted) return;
        _showToast(
          'Marked ${outcome.examDaysMarked} Exam Day(s) & added ${outcome.createdTasks.length} reminder(s)!',
        );
      }
      return;
    }

    if (resolvedKind == ImportKind.fullBackup && parsed.backupData != null) {
      final restored = await showModalBottomSheet<RestoredProfileValues>(
        context: context,
        isScrollControlled: true,
        builder: (_) =>
            _BackupRestorePreviewSheet(backup: parsed.backupData!),
      );
      if (restored != null && mounted) {
        setState(() {
          _userName = restored.userName;
          _greetingPrefix = restored.greetingPrefix;
          _semester = restored.semester;
          _isDarkMode = restored.isDarkMode;
        });
        widget.onRestoreApplied(
          restored.userName,
          restored.greetingPrefix,
          restored.semester,
          restored.isDarkMode,
        );
        await _loadSettingsData();
        if (!mounted) return;
        _showToast('Full offline backup restored!');
      }
    }
  }

  Future<void> _exportWeeklyTimetable() async {
    final jsonText = await ImportExportService.exportWeeklyTimetableJson();
    if (!mounted) return;
    if (_stats.activeLectures == 0) {
      _showToast('No active weekly lectures to export yet.');
      return;
    }
    await showDialog<void>(
      context: context,
      builder: (_) => _ExportJsonDialog(
        title: 'Share Weekly Timetable',
        subtitle:
            'Copy this JSON and share it with classmates so they can import the exact schedule in Settings (no subject codes included).',
        jsonText: jsonText,
      ),
    );
  }

  Future<void> _exportFullBackup() async {
    final jsonText = await ImportExportService.exportFullBackupJson();
    if (!mounted) return;
    await showDialog<void>(
      context: context,
      builder: (_) => _ExportJsonDialog(
        title: 'Offline Full Backup JSON',
        subtitle:
            'Copy and save this lightweight backup in Google Drive, Notes, or a self-chat so you can restore all data anytime.',
        jsonText: jsonText,
      ),
    );
  }

  Future<void> _confirmResetAllData() async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Reset all app data?'),
        content: const Text(
          'This deletes all attendance records, monthly reports, timetables, syllabus items, tasks, focus sessions, and your saved profile. Export a backup first if you want to keep a copy.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            style: FilledButton.styleFrom(
              backgroundColor: const Color(0xFFDC2626),
            ),
            onPressed: () => Navigator.pop(dialogContext, true),
            child: const Text('Reset Everything'),
          ),
        ],
      ),
    );
    if (confirmed != true) return;

    final tasks = await DatabaseHelper.instance.getAllTasks();
    for (final task in tasks) {
      final id = task.id;
      if (id != null) {
        await NotificationService.instance.cancelTaskReminders(id);
      }
    }
    await DatabaseHelper.instance.clearAllData();
    final prefs = await SharedPreferences.getInstance();
    await prefs.clear();

    if (!mounted) return;
    widget.onAppReset();
    Navigator.of(context).popUntil((route) => route.isFirst);
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return Scaffold(
      appBar: AppBar(
        title: const Text(
          'Settings',
          style: TextStyle(fontWeight: FontWeight.w700),
        ),
      ),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : ListView(
              padding: const EdgeInsets.fromLTRB(16, 8, 16, 28),
              children: [
                // 1. Profile & Appearance
                const _SectionHeading(title: 'Profile & Appearance'),
                Card(
                  clipBehavior: Clip.antiAlias,
                  child: Column(
                    children: [
                      ListTile(
                        leading: const Icon(Icons.person_outline_rounded),
                        title: Text(
                          _displayName,
                          style: const TextStyle(fontWeight: FontWeight.w700),
                        ),
                        subtitle: Text(
                          'Semester $_semester • Edit name, title or sem',
                        ),
                        trailing: const Icon(Icons.chevron_right_rounded),
                        onTap: _openEditProfile,
                      ),
                      const Divider(height: 1),
                      SwitchListTile(
                        secondary: Icon(
                          _isDarkMode
                              ? Icons.dark_mode_outlined
                              : Icons.light_mode_outlined,
                        ),
                        title: const Text('Dark Mode'),
                        subtitle: Text(
                          _isDarkMode ? 'Dark theme active' : 'Light theme active',
                        ),
                        value: _isDarkMode,
                        onChanged: (_) => _handleToggleTheme(),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 16),

                // 2. Offline Reminders
                const _SectionHeading(title: 'Offline Deadline Reminders'),
                Card(
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(16, 6, 16, 14),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        SwitchListTile(
                          contentPadding: EdgeInsets.zero,
                          title: const Text('Enable offline notifications'),
                          subtitle: const Text(
                            'Alerts before deadlines & due morning',
                          ),
                          value: _notificationsEnabled,
                          onChanged: _toggleNotifications,
                        ),
                        const SizedBox(height: 4),
                        Text(
                          'Remind me before deadline:',
                          style: theme.textTheme.labelMedium?.copyWith(
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                        const SizedBox(height: 8),
                        Wrap(
                          spacing: 6,
                          runSpacing: 6,
                          children: [1, 2, 3, 4, 5].map((day) {
                            return ChoiceChip(
                              label: Text('${day}d'),
                              selected: _reminderDays == day,
                              onSelected: _notificationsEnabled
                                  ? (_) => _changeReminderDays(day)
                                  : null,
                            );
                          }).toList(),
                        ),
                        const SizedBox(height: 10),
                        OutlinedButton.icon(
                          onPressed: () async {
                            await NotificationService.instance
                                .showTestNotification();
                            if (!mounted) return;
                            _showToast(
                              'Test reminder sent! Check notifications.',
                            );
                          },
                          icon: const Icon(
                            Icons.notifications_outlined,
                            size: 18,
                          ),
                          label: const Text('Send Test Alert'),
                        ),
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: 16),

                // 3. Gemini Timetable Import & Sharing
                const _SectionHeading(title: 'Timetable Import & Sharing'),
                Card(
                  clipBehavior: Clip.antiAlias,
                  child: Column(
                    children: [
                      ListTile(
                        leading: const Icon(Icons.content_copy_rounded),
                        title: const Text('Copy Prompt for Gemini'),
                        subtitle: const Text(
                          'Optionally enter Branch, Div & Batch first',
                        ),
                        trailing: const Icon(Icons.chevron_right_rounded),
                        onTap: _openCopyPromptSheet,
                      ),
                      const Divider(height: 1),
                      ListTile(
                        leading: const Icon(Icons.file_upload_outlined),
                        title: const Text('Import Timetable / Exam JSON'),
                        subtitle: const Text(
                          'Auto-detects flat or nested weekly, exam, or backup',
                        ),
                        trailing: const Icon(Icons.chevron_right_rounded),
                        onTap: _openImportJsonFlow,
                      ),
                      const Divider(height: 1),
                      ListTile(
                        leading: const Icon(Icons.share_outlined),
                        title: const Text('Share Weekly Timetable JSON'),
                        subtitle: Text(
                          '${_stats.activeLectures} active regular lecture(s)',
                        ),
                        trailing: const Icon(Icons.chevron_right_rounded),
                        onTap: _exportWeeklyTimetable,
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 16),

                // 4. Offline Full Backup & Restore
                const _SectionHeading(title: 'Offline Backup & Restore'),
                Card(
                  clipBehavior: Clip.antiAlias,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Padding(
                        padding: const EdgeInsets.fromLTRB(16, 14, 16, 10),
                        child: Wrap(
                          spacing: 6,
                          runSpacing: 6,
                          children: [
                            _CountPill(
                              label: '${_stats.activeLectures} lectures',
                            ),
                            _CountPill(
                              label: '${_stats.attendanceRecords} attendance',
                            ),
                            _CountPill(
                              label: '${_stats.monthlyReports} reports',
                            ),
                            _CountPill(
                              label: '${_stats.syllabusTopics} topics',
                            ),
                            _CountPill(label: '${_stats.tasks} tasks'),
                            _CountPill(label: '${_stats.focusSessions} focus'),
                          ],
                        ),
                      ),
                      const Divider(height: 1),
                      ListTile(
                        leading: const Icon(Icons.backup_outlined),
                        title: const Text('Export Full Backup JSON'),
                        subtitle: const Text(
                          'All attendance, reports, syllabus, tasks & profile',
                        ),
                        trailing: const Icon(Icons.chevron_right_rounded),
                        onTap: _exportFullBackup,
                      ),
                      const Divider(height: 1),
                      ListTile(
                        leading: const Icon(Icons.restore_rounded),
                        title: const Text('Restore Backup JSON'),
                        subtitle: const Text(
                          'Paste a saved backup to recover everything offline',
                        ),
                        trailing: const Icon(Icons.chevron_right_rounded),
                        onTap: _openImportJsonFlow,
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 16),

                // 5. Danger Zone
                const _SectionHeading(title: 'Reset'),
                Card(
                  clipBehavior: Clip.antiAlias,
                  child: ListTile(
                    leading: const Icon(
                      Icons.delete_forever_outlined,
                      color: Color(0xFFDC2626),
                    ),
                    title: const Text(
                      'Reset All App Data',
                      style: TextStyle(
                        color: Color(0xFFDC2626),
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    subtitle: const Text(
                      'Erase local records & return to blank setup screen',
                    ),
                    onTap: _confirmResetAllData,
                  ),
                ),
                const SizedBox(height: 18),

                Center(
                  child: Text(
                    'Study Tracker v1.0.0 • 100% Offline Local Storage',
                    style: theme.textTheme.labelSmall?.copyWith(
                      color: theme.colorScheme.onSurfaceVariant,
                    ),
                  ),
                ),
              ],
            ),
    );
  }
}

class _SectionHeading extends StatelessWidget {
  final String title;

  const _SectionHeading({required this.title});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.only(left: 4, bottom: 6),
      child: Text(
        title,
        style: theme.textTheme.labelLarge?.copyWith(
          color: theme.colorScheme.primary,
          fontWeight: FontWeight.w700,
        ),
      ),
    );
  }
}

class _CountPill extends StatelessWidget {
  final String label;

  const _CountPill({required this.label});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 3),
      decoration: BoxDecoration(
        color: theme.colorScheme.primaryContainer.withOpacity(0.6),
        borderRadius: BorderRadius.circular(10),
      ),
      child: Text(
        label,
        style: theme.textTheme.labelSmall?.copyWith(
          color: theme.colorScheme.onPrimaryContainer,
          fontWeight: FontWeight.w700,
        ),
      ),
    );
  }
}

// ---- Optional Branch / Division / Batch Prompt Builder ----
class _GeminiPromptBuilderSheet extends StatefulWidget {
  const _GeminiPromptBuilderSheet();

  @override
  State<_GeminiPromptBuilderSheet> createState() =>
      _GeminiPromptBuilderSheetState();
}

class _GeminiPromptBuilderSheetState extends State<_GeminiPromptBuilderSheet> {
  final _branchController = TextEditingController();
  final _divisionController = TextEditingController();
  final _batchController = TextEditingController();
  final _extraBatchController = TextEditingController();

  @override
  void dispose() {
    _branchController.dispose();
    _divisionController.dispose();
    _batchController.dispose();
    _extraBatchController.dispose();
    super.dispose();
  }

  Future<void> _copyAndClose() async {
    final prompt = ImportExportService.buildGeminiPrompt(
      branch: _branchController.text,
      division: _divisionController.text,
      batch: _batchController.text,
      extraBatch: _extraBatchController.text,
    );
    await Clipboard.setData(ClipboardData(text: prompt));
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
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              'Prepare Gemini Prompt',
              style: theme.textTheme.titleMedium?.copyWith(
                fontWeight: FontWeight.w700,
              ),
            ),
            const SizedBox(height: 4),
            Text(
              'Fill only what appears on your photo (leave others blank). Works for weekly class sheets and exam timetables.',
              style: theme.textTheme.bodySmall?.copyWith(
                color: theme.colorScheme.onSurfaceVariant,
              ),
            ),
            const SizedBox(height: 12),
            Row(
              children: [
                Expanded(
                  child: TextField(
                    controller: _branchController,
                    decoration: InputDecoration(
                      labelText: 'Branch (opt)',
                      hintText: 'e.g., INFT',
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(12),
                      ),
                    ),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: TextField(
                    controller: _divisionController,
                    decoration: InputDecoration(
                      labelText: 'Division (opt)',
                      hintText: 'e.g., Div D',
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(12),
                      ),
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 10),
            Row(
              children: [
                Expanded(
                  child: TextField(
                    controller: _batchController,
                    decoration: InputDecoration(
                      labelText: 'Lab Batch (opt)',
                      hintText: 'e.g., D1',
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(12),
                      ),
                    ),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: TextField(
                    controller: _extraBatchController,
                    decoration: InputDecoration(
                      labelText: '2nd Batch (opt)',
                      hintText: 'PCE/WS e.g., D1',
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(12),
                      ),
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 14),
            FilledButton.icon(
              onPressed: _copyAndClose,
              icon: const Icon(Icons.content_copy_rounded),
              label: const Text('Copy Prompt for Gemini'),
            ),
          ],
        ),
      ),
    );
  }
}

// ---- Multi-Branch / Multi-Division Picker Sheet ----
class _GroupPickerSheet extends StatelessWidget {
  final GroupOptionList options;

  const _GroupPickerSheet({required this.options});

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
              'Select Your Branch / Division',
              style: theme.textTheme.titleMedium?.copyWith(
                fontWeight: FontWeight.w700,
              ),
            ),
            const SizedBox(height: 4),
            Text(
              'This file contains ${options.length} schedules. Pick yours to preview before importing.',
              style: theme.textTheme.bodySmall?.copyWith(
                color: theme.colorScheme.onSurfaceVariant,
              ),
            ),
            const SizedBox(height: 12),
            ConstrainedBox(
              constraints: const BoxConstraints(maxHeight: 280),
              child: ListView.separated(
                shrinkWrap: true,
                itemCount: options.length,
                separatorBuilder: (_, __) => const Divider(height: 1),
                itemBuilder: (context, index) {
                  final opt = options[index];
                  final kindWord =
                      opt.examRows.isNotEmpty ? 'exam(s)' : 'lecture(s)';
                  return ListTile(
                    contentPadding: EdgeInsets.zero,
                    leading: const Icon(Icons.account_tree_outlined),
                    title: Text(
                      opt.label,
                      style: const TextStyle(fontWeight: FontWeight.w700),
                    ),
                    subtitle: Text('${opt.count} $kindWord'),
                    trailing: const Icon(Icons.chevron_right_rounded),
                    onTap: () => Navigator.of(context).pop(opt),
                  );
                },
              ),
            ),
          ],
        ),
      ),
    );
  }
}

// ---- Paste & Auto-Detect JSON Sheet ----
class _JsonPasteSheet extends StatefulWidget {
  final String title;
  final String subtitle;

  const _JsonPasteSheet({required this.title, required this.subtitle});

  @override
  State<_JsonPasteSheet> createState() => _JsonPasteSheetState();
}

class _JsonPasteSheetState extends State<_JsonPasteSheet> {
  final _controller = TextEditingController();
  String? _errorText;

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  Future<void> _pasteClipboard() async {
    final data = await Clipboard.getData(Clipboard.kTextPlain);
    final text = data?.text ?? '';
    if (text.trim().isEmpty) {
      if (!mounted) return;
      setState(() {
        _errorText = 'Clipboard is empty.';
      });
      return;
    }
    if (!mounted) return;
    setState(() {
      _controller.text = text;
      _errorText = null;
    });
  }

  void _validateAndContinue() {
    final result = ImportExportService.parseJsonInput(_controller.text);
    if (!result.isValid) {
      setState(() {
        _errorText = result.errorMessage;
      });
      return;
    }
    Navigator.of(context).pop(result);
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final bottomInset = MediaQuery.of(context).viewInsets.bottom;

    return Padding(
      padding: EdgeInsets.fromLTRB(20, 20, 20, 20 + bottomInset),
      child: SingleChildScrollView(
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
            const SizedBox(height: 12),
            Align(
              alignment: Alignment.centerLeft,
              child: OutlinedButton.icon(
                onPressed: _pasteClipboard,
                icon: const Icon(Icons.paste_rounded, size: 18),
                label: const Text('Paste from Clipboard'),
              ),
            ),
            const SizedBox(height: 10),
            TextField(
              controller: _controller,
              maxLines: 7,
              style: const TextStyle(fontFamily: 'monospace', fontSize: 12),
              decoration: InputDecoration(
                hintText: '{\n  "type": "weekly_timetable",\n  ...\n}',
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(12),
                ),
              ),
              onChanged: (_) {
                if (_errorText != null) {
                  setState(() {
                    _errorText = null;
                  });
                }
              },
            ),
            if (_errorText != null) ...[
              const SizedBox(height: 8),
              Text(
                _errorText!,
                style: const TextStyle(
                  color: Color(0xFFDC2626),
                  fontSize: 12,
                ),
              ),
            ],
            const SizedBox(height: 14),
            FilledButton.icon(
              onPressed: _validateAndContinue,
              icon: const Icon(Icons.preview_rounded),
              label: const Text('Preview & Continue'),
            ),
          ],
        ),
      ),
    );
  }
}

// ---- Weekly Timetable Import Preview (with row removal) ----
class _WeeklyImportPreviewSheet extends StatefulWidget {
  final TimetableList slots;

  const _WeeklyImportPreviewSheet({required this.slots});

  @override
  State<_WeeklyImportPreviewSheet> createState() =>
      _WeeklyImportPreviewSheetState();
}

class _WeeklyImportPreviewSheetState extends State<_WeeklyImportPreviewSheet> {
  late TimetableList _editableSlots;
  bool _replaceExisting = true;
  bool _importing = false;

  @override
  void initState() {
    super.initState();
    _editableSlots = List<TimetableSlot>.from(widget.slots);
  }

  Future<void> _apply() async {
    if (_importing || _editableSlots.isEmpty) return;
    setState(() {
      _importing = true;
    });
    final added = await DatabaseHelper.instance.importWeeklyTimetable(
      slots: _editableSlots,
      replaceExisting: _replaceExisting,
    );
    if (!mounted) return;
    Navigator.of(context).pop(added);
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final groupedCounts = <String, int>{};
    for (final slot in _editableSlots) {
      groupedCounts[slot.dayOfWeek] = (groupedCounts[slot.dayOfWeek] ?? 0) + 1;
    }

    return SafeArea(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(20, 20, 20, 20),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              'Detected: Weekly Timetable',
              style: theme.textTheme.titleMedium?.copyWith(
                fontWeight: FontWeight.w700,
              ),
            ),
            const SizedBox(height: 4),
            Text(
              '${_editableSlots.length} lecture(s) across ${groupedCounts.length} day(s). Tap × to remove any row before importing. Past attendance stays safe.',
              style: theme.textTheme.bodySmall?.copyWith(
                color: theme.colorScheme.onSurfaceVariant,
              ),
            ),
            const SizedBox(height: 10),
            Wrap(
              spacing: 6,
              runSpacing: 6,
              children: [
                ChoiceChip(
                  label: const Text('Replace Active Schedule'),
                  selected: _replaceExisting,
                  onSelected: (_) => setState(() => _replaceExisting = true),
                ),
                ChoiceChip(
                  label: const Text('Add Alongside'),
                  selected: !_replaceExisting,
                  onSelected: (_) => setState(() => _replaceExisting = false),
                ),
              ],
            ),
            const SizedBox(height: 10),
            ConstrainedBox(
              constraints: const BoxConstraints(maxHeight: 260),
              child: ListView.separated(
                shrinkWrap: true,
                itemCount: _editableSlots.length,
                separatorBuilder: (_, __) => const Divider(height: 1),
                itemBuilder: (context, index) {
                  final slot = _editableSlots[index];
                  return ListTile(
                    dense: true,
                    contentPadding: EdgeInsets.zero,
                    title: Text(
                      slot.subjectName,
                      style: const TextStyle(fontWeight: FontWeight.w600),
                    ),
                    subtitle: Text(
                      '${slot.dayOfWeek} • ${_formatDisplayTime(slot.startTime)} – ${_formatDisplayTime(slot.endTime)}',
                    ),
                    trailing: IconButton(
                      tooltip: 'Remove',
                      visualDensity: VisualDensity.compact,
                      icon: const Icon(Icons.close_rounded, size: 18),
                      onPressed: () {
                        setState(() {
                          _editableSlots.removeAt(index);
                        });
                      },
                    ),
                  );
                },
              ),
            ),
            const SizedBox(height: 14),
            FilledButton.icon(
              onPressed: (_importing || _editableSlots.isEmpty) ? null : _apply,
              icon: const Icon(Icons.check_rounded),
              label: Text('Import ${_editableSlots.length} Lectures'),
            ),
          ],
        ),
      ),
    );
  }
}

// ---- Exam Timetable Import Preview (with exam-round filter & row removal) ----
class _ExamImportPreviewSheet extends StatefulWidget {
  final ExamList exams;

  const _ExamImportPreviewSheet({required this.exams});

  @override
  State<_ExamImportPreviewSheet> createState() => _ExamImportPreviewSheetState();
}

class _ExamImportPreviewSheetState extends State<_ExamImportPreviewSheet> {
  late ExamList _editableExams;
  List<String> _examRounds = [];
  String _selectedRound = 'ALL';
  int _existingAttCount = 0;
  bool _importing = false;

  @override
  void initState() {
    super.initState();
    _editableExams = List<ExamSeedRow>.from(widget.exams);
    final seen = <String>{};
    for (final exam in widget.exams) {
      final name = exam.examName.trim();
      if (name.isNotEmpty && !seen.contains(name)) {
        seen.add(name);
        _examRounds.add(name);
      }
    }
    _checkAttendanceConflicts();
  }

  ExamList get _visibleExams {
    if (_selectedRound == 'ALL') return _editableExams;
    return _editableExams
        .where((e) => e.examName.trim() == _selectedRound)
        .toList();
  }

  Future<void> _checkAttendanceConflicts() async {
    final dates = _visibleExams.map((e) => e.date).toList();
    final count = await DatabaseHelper.instance.countAttendanceOnDates(dates);
    if (!mounted) return;
    setState(() {
      _existingAttCount = count;
    });
  }

  String _formatDateLabel(String isoDate) {
    final parts = isoDate.split('-');
    if (parts.length == 3) {
      final y = int.tryParse(parts[0]);
      final m = int.tryParse(parts[1]);
      final d = int.tryParse(parts[2]);
      if (y != null && m != null && d != null) {
        return DateFormat('EEE, d MMM yyyy').format(DateTime(y, m, d));
      }
    }
    return isoDate;
  }

  Future<void> _apply() async {
    final target = _visibleExams;
    if (_importing || target.isEmpty) return;
    setState(() {
      _importing = true;
    });

    final outcome = await DatabaseHelper.instance.importExamTimetable(
      exams: target,
    );

    if (outcome.createdTasks.isNotEmpty) {
      await NotificationService.instance.requestPermission();
      for (final task in outcome.createdTasks) {
        await NotificationService.instance.scheduleTaskReminders(task);
      }
    }

    if (!mounted) return;
    Navigator.of(context).pop(outcome);
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final visible = _visibleExams;
    final distinctDays = visible.map((e) => e.date).toSet().length;

    return SafeArea(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(20, 20, 20, 20),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              'Detected: Exam Timetable',
              style: theme.textTheme.titleMedium?.copyWith(
                fontWeight: FontWeight.w700,
              ),
            ),
            const SizedBox(height: 4),
            Text(
              '${visible.length} exam(s) across $distinctDays date(s). Tap × to remove any entry. Each date is marked Exam Day and added to Tasks.',
              style: theme.textTheme.bodySmall?.copyWith(
                color: theme.colorScheme.onSurfaceVariant,
              ),
            ),
            if (_examRounds.length >= 2) ...[
              const SizedBox(height: 10),
              Wrap(
                spacing: 6,
                runSpacing: 6,
                children: [
                  ChoiceChip(
                    label: const Text('All'),
                    selected: _selectedRound == 'ALL',
                    onSelected: (_) {
                      setState(() {
                        _selectedRound = 'ALL';
                      });
                      _checkAttendanceConflicts();
                    },
                  ),
                  ..._examRounds.map((round) {
                    return ChoiceChip(
                      label: Text(round),
                      selected: _selectedRound == round,
                      onSelected: (_) {
                        setState(() {
                          _selectedRound = round;
                        });
                        _checkAttendanceConflicts();
                      },
                    );
                  }),
                ],
              ),
            ],
            if (_existingAttCount > 0) ...[
              const SizedBox(height: 10),
              Container(
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(
                  color: const Color(0xFFF59E0B).withOpacity(0.14),
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Text(
                  'Heads up: $_existingAttCount already-marked lecture(s) fall on these exam date(s) and will be cleared when marked Exam Day.',
                  style: const TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                    color: Color(0xFFB45309),
                  ),
                ),
              ),
            ],
            const SizedBox(height: 10),
            ConstrainedBox(
              constraints: const BoxConstraints(maxHeight: 260),
              child: ListView.separated(
                shrinkWrap: true,
                itemCount: visible.length,
                separatorBuilder: (_, __) => const Divider(height: 1),
                itemBuilder: (context, index) {
                  final exam = visible[index];
                  final label = exam.examName.isEmpty
                      ? exam.subjectName
                      : '${exam.examName}: ${exam.subjectName}';
                  return ListTile(
                    dense: true,
                    contentPadding: EdgeInsets.zero,
                    title: Text(
                      label,
                      style: const TextStyle(fontWeight: FontWeight.w600),
                    ),
                    subtitle: Text(
                      '${_formatDateLabel(exam.date)} • ${_formatDisplayTime(exam.startTime)} – ${_formatDisplayTime(exam.endTime)}',
                    ),
                    trailing: IconButton(
                      tooltip: 'Remove',
                      visualDensity: VisualDensity.compact,
                      icon: const Icon(Icons.close_rounded, size: 18),
                      onPressed: () {
                        setState(() {
                          _editableExams.remove(exam);
                        });
                        _checkAttendanceConflicts();
                      },
                    ),
                  );
                },
              ),
            ),
            const SizedBox(height: 14),
            FilledButton.icon(
              onPressed: (_importing || visible.isEmpty) ? null : _apply,
              icon: const Icon(Icons.check_rounded),
              label: Text('Apply ${visible.length} Exams'),
            ),
          ],
        ),
      ),
    );
  }
}

// ---- Full Backup Restore Preview ----
class _BackupRestorePreviewSheet extends StatefulWidget {
  final ParsedBackupData backup;

  const _BackupRestorePreviewSheet({required this.backup});

  @override
  State<_BackupRestorePreviewSheet> createState() =>
      _BackupRestorePreviewSheetState();
}

class _BackupRestorePreviewSheetState
    extends State<_BackupRestorePreviewSheet> {
  bool _restoring = false;

  Future<void> _restore() async {
    if (_restoring) return;
    setState(() {
      _restoring = true;
    });
    try {
      final restored = await ImportExportService.applyFullBackup(widget.backup);
      if (!mounted) return;
      Navigator.of(context).pop(restored);
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _restoring = false;
      });
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Restore failed: $e'),
          behavior: SnackBarBehavior.floating,
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final b = widget.backup;
    final dateText = b.exportedAt.length >= 10
        ? b.exportedAt.substring(0, 10)
        : 'Unknown date';

    return SafeArea(
      child: Padding(
        padding: const EdgeInsets.all(20),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              'Detected: Full App Backup',
              style: theme.textTheme.titleMedium?.copyWith(
                fontWeight: FontWeight.w700,
              ),
            ),
            const SizedBox(height: 4),
            Text(
              'Backup date: $dateText. Restoring replaces your current local data and reschedules pending alerts.',
              style: theme.textTheme.bodySmall?.copyWith(
                color: theme.colorScheme.onSurfaceVariant,
              ),
            ),
            const SizedBox(height: 12),
            Wrap(
              spacing: 6,
              runSpacing: 6,
              children: [
                _CountPill(label: '${b.lectureCount} timetable rows'),
                _CountPill(label: '${b.attendanceCount} attendance'),
                _CountPill(label: '${b.reportCount} reports'),
                _CountPill(label: '${b.syllabusCount} topics'),
                _CountPill(label: '${b.taskCount} tasks'),
                _CountPill(label: '${b.focusCount} focus'),
              ],
            ),
            const SizedBox(height: 16),
            FilledButton.icon(
              onPressed: _restoring ? null : _restore,
              icon: const Icon(Icons.restore_rounded),
              label: Text(_restoring ? 'Restoring...' : 'Restore Backup Now'),
            ),
          ],
        ),
      ),
    );
  }
}

// ---- Reusable Copy / Export JSON Dialog ----
class _ExportJsonDialog extends StatelessWidget {
  final String title;
  final String subtitle;
  final String jsonText;

  const _ExportJsonDialog({
    required this.title,
    required this.subtitle,
    required this.jsonText,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final kb = (jsonText.length / 1024.0).toStringAsFixed(1);

    return AlertDialog(
      title: Text(title),
      content: SizedBox(
        width: double.maxFinite,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              '$subtitle ($kb KB)',
              style: theme.textTheme.bodySmall?.copyWith(
                color: theme.colorScheme.onSurfaceVariant,
              ),
            ),
            const SizedBox(height: 10),
            Container(
              constraints: const BoxConstraints(maxHeight: 240),
              width: double.infinity,
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(
                color: theme.colorScheme.surfaceContainerHighest.withOpacity(0.6),
                borderRadius: BorderRadius.circular(10),
              ),
              child: SingleChildScrollView(
                child: SelectableText(
                  jsonText,
                  style: const TextStyle(fontFamily: 'monospace', fontSize: 11),
                ),
              ),
            ),
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: const Text('Close'),
        ),
        FilledButton.icon(
          onPressed: () async {
            await Clipboard.setData(ClipboardData(text: jsonText));
            if (!context.mounted) return;
            Navigator.pop(context);
            ScaffoldMessenger.of(context).showSnackBar(
              const SnackBar(
                content: Text('JSON copied to clipboard!'),
                behavior: SnackBarBehavior.floating,
              ),
            );
          },
          icon: const Icon(Icons.copy_rounded, size: 18),
          label: const Text('Copy JSON'),
        ),
      ],
    );
  }
}
