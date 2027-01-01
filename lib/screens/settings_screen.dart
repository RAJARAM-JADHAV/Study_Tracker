import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:intl/intl.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../db/database_helper.dart';
import '../services/import_export_service.dart';
import '../services/notification_service.dart';
import 'profile_setup_screen.dart';

typedef SplitSelectionMap = Map<String, String>;
typedef SplitGroupMap = Map<String, _SplitGroup>;
typedef EntryKeyMap = Map<WeeklyImportEntry, String>;
typedef EntrySet = Set<WeeklyImportEntry>;

const String _smartReadFirstPrompt = '''
You are reading a college or university timetable photo/PDF for the Study Tracker app.
Follow these 3 steps strictly. Do NOT ask irrelevant questions and do NOT output JSON until all needed choices are confirmed.

STEP 1 - READ & UNDERSTAND THE ATTACHED FILE FIRST:
Inspect the entire timetable, headers, footnotes, legends, room codes, and roll/ID tables:
- Identify whether it is a REGULAR CLASS TIMETABLE (weekdays/cycles/slots) or a DATED EXAM TIMETABLE (calendar dates).
- List all programs/branches, sections/divisions, semesters, or exam rounds visible.
- Expand subject abbreviations/codes using any legend on the sheet (including slot/cycle mappings like A1/TA1/PB3 if shown).
- Inspect EVERY time slot independently for parallel/split cells:
  * Check if some slots split into 2 groups (e.g., G1/G2), others into 3 groups (e.g., G1/G2/G3), or 4+ groups.
  * Check EVERY roll/ID-number legend separately (one student can belong to different group labels in 2-part vs 3-part splits).
  * Check for electives, minors, parallel subjects, or different practical/workshop/tutorial tracks.
- Notice any blurry, cut-off, or ambiguous cells.

STEP 2 - ASK ONLY WHAT IS ACTUALLY NEEDED:
- If ANY choice or ambiguity exists on THIS sheet, briefly summarize what you found in 2-3 short lines, then ask ONLY the exact questions needed (with the exact options printed on the sheet). Examples:
  * Multiple branches/programs? Ask which one.
  * Multiple sections/divisions? Ask which one.
  * Roll/ID ranges differ across splits? Ask for Roll/ID number (or ask their group for each split type separately).
  * Multiple electives/optional tracks? Ask which they take.
  * Multiple exam rounds? Ask if they want all or just one round.
  * Blurry/unclear cell? Quote what you read and ask to confirm.
- Do NOT ask questions for things NOT present on this sheet (for example, do not ask for lab batches on an exam timetable).
- Wait for my answer. If nothing is missing or ambiguous, skip straight to Step 3.

STEP 3 - OUTPUT ONE CLEAN FLAT JSON (NO EXTRA TEXT, NO NESTED GROUPING):
1) For a REGULAR CLASS timetable ("type": "weekly_timetable"):
   - Put ALL items in ONE flat top-level "lectures" array (do NOT group by day, slot, or batch).
   - Expand multi-day shorthand (MWF, TTh, Mon/Wed/Fri) into separate objects, one per weekday.
   - Skip breaks (tea, lunch, recess), passing intervals, and blank/"--" cells.
   - Merge consecutive identical lab/practical/workshop blocks into one start_time and end_time.
   - Match slash-separated courses to slash-separated groups by position (1st course = 1st group, 2nd = 2nd, etc.).
   - Keep ONLY my confirmed branch, section, electives, and exact group for EACH split type (plus whole-class sessions).
   - Infer "session_type" accurately even if "Practical" is never printed:
     * "practical": lab/PR/P/workshop/studio/clinic/ward/posting/practicum/fieldwork tag, OR lab/studio room code, OR group-split block lasting 1.5-3+ hours, OR group-split lab/coding/science/applied course.
     * "tutorial": tutorial/tut/T/recitation/problem-solving tag, OR 1-hour group-split theory/math/discussion session.
     * "lecture": regular whole-class theory period with no group split.
   - Keep "subject_name" clean (NO batch codes, NO "(Lab)"/"(Prac)", NO course codes). Put group ONLY in "batch" ("" for whole-class).
   - Use full English weekday ("Monday".."Sunday") and 24-hour "HH:mm" times.
   Format:
   {
     "type": "weekly_timetable",
     "lectures": [
       {"day": "Monday", "subject_name": "Physics", "start_time": "09:00", "end_time": "10:00", "session_type": "lecture", "batch": ""},
       {"day": "Monday", "subject_name": "Chemistry", "start_time": "10:15", "end_time": "12:15", "session_type": "practical", "batch": "G1"}
     ]
   }

2) For a DATED EXAM timetable ("type": "exam_timetable"):
   - Put ALL exams in ONE flat top-level "exams" array (do NOT group by round or branch).
   - Keep ONLY my confirmed branch/program and round(s). Skip blank/"--" cells.
   - If a cell prints its own time (e.g., in brackets), use that time instead of the row time and remove the time from subject_name.
   - Use "YYYY-MM-DD" for date and 24-hour "HH:mm" for times.
   Format:
   {
     "type": "exam_timetable",
     "exams": [
       {"exam_name": "Mid-Term 1", "date": "2027-02-10", "subject_name": "Data Structures", "start_time": "10:00", "end_time": "11:30"}
     ]
   }
''';

class _SplitGroup {
  final String key;
  final int partCount;
  final StringList batches;
  final StringSet subjects = {};
  final StringSet days = {};
  final StringSet types = {};

  _SplitGroup({
    required this.key,
    required this.partCount,
    required this.batches,
  });

  String get subjectPreview {
    final list = subjects.toList()..sort();
    if (list.length <= 3) return list.join(', ');
    final extra = list.length - 3;
    return list.sublist(0, 3).join(', ') + ' +' + extra.toString() + ' more';
  }

  String get dayPreview {
    const order = ['Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat', 'Sun'];
    final list = days.toList();
    list.sort((a, b) => order.indexOf(a).compareTo(order.indexOf(b)));
    return list.join(', ');
  }

  String get kindLabel {
    if (types.length == 1 && types.first == 'tutorial') {
      return 'tutorial split';
    }
    if (types.length == 1 && types.first == 'lecture') {
      return 'parallel split';
    }
    if (types.contains('practical') && types.contains('tutorial')) {
      return 'practical/tutorial split';
    }
    return 'practical split';
  }
}

String _formatDisplayTime(String hhmm) {
  final parts = hhmm.split(':');
  if (parts.length != 2) return hhmm;
  final hour = int.tryParse(parts[0]);
  final minute = int.tryParse(parts[1]);
  if (hour == null || minute == null) return hhmm;
  final suffix = hour >= 12 ? 'PM' : 'AM';
  final displayHour = hour % 12 == 0 ? 12 : hour % 12;
  return displayHour.toString() +
      ':' +
      minute.toString().padLeft(2, '0') +
      ' ' +
      suffix;
}

String _shortDay(String fullDay) {
  if (fullDay.length <= 3) return fullDay;
  return fullDay.substring(0, 3);
}

int _hhmmToMinutes(String hhmm) {
  final parts = hhmm.split(':');
  if (parts.length != 2) return 0;
  return (int.tryParse(parts[0]) ?? 0) * 60 + (int.tryParse(parts[1]) ?? 0);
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
    return prefix.isEmpty ? name : prefix + ' ' + name;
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
    if (value) await NotificationService.instance.requestPermission();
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
    _showToast(
      'Alerts set to ' +
          days.toString() +
          (days == 1 ? ' day' : ' days') +
          ' before deadline',
    );
  }

  Future<void> _copySmartPrompt() async {
    await Clipboard.setData(const ClipboardData(text: _smartReadFirstPrompt));
    if (!mounted) return;
    _showToast(
      'Smart prompt copied! Attach your photo/PDF in Gemini & paste.',
    );
  }

  Future<void> _openCopyPromptSheet() async {
    final copied = await showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      builder: (_) => const _GeminiPromptBuilderSheet(),
    );
    if (copied == true && mounted) {
      _showToast('Custom prompt copied! Attach your timetable photo & paste.');
    }
  }

  Future<void> _openImportJsonFlow() async {
    final parsed = await showModalBottomSheet<ParsedImportResult>(
      context: context,
      isScrollControlled: true,
      builder: (_) => const _JsonPasteSheet(
        title: 'Import Timetable or Backup JSON',
        subtitle:
            'Paste JSON from Gemini (or a friend\'s shared message). The app reads it first and asks only for conflicts or splits it actually finds.',
      ),
    );
    if (parsed == null || !parsed.isValid || !mounted) return;

    WeeklyEntryList selectedWeekly = parsed.weeklyEntries;
    ExamList selectedExams = parsed.examRows;
    ImportKind? resolvedKind = parsed.kind;

    if (parsed.needsGroupSelection) {
      final chosen = await showModalBottomSheet<ImportGroupOption>(
        context: context,
        isScrollControlled: true,
        builder: (_) => _GroupPickerSheet(options: parsed.groupOptions),
      );
      if (chosen == null || !mounted) return;
      selectedWeekly = chosen.weeklyEntries;
      selectedExams = chosen.examRows;
      resolvedKind = chosen.examRows.isNotEmpty
          ? ImportKind.examTimetable
          : ImportKind.weeklyTimetable;
    }

    if (resolvedKind == ImportKind.weeklyTimetable) {
      final addedCount = await showModalBottomSheet<int>(
        context: context,
        isScrollControlled: true,
        builder: (_) => _WeeklyImportPreviewSheet(entries: selectedWeekly),
      );
      if (addedCount != null && mounted) {
        widget.onDataChanged();
        await _loadSettingsData();
        if (!mounted) return;
        _showToast('Imported ' + addedCount.toString() + ' session(s) cleanly!');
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
          'Marked ' +
              outcome.examDaysMarked.toString() +
              ' Exam Day(s) & added ' +
              outcome.createdTasks.length.toString() +
              ' reminder(s)!',
        );
      }
      return;
    }

    if (resolvedKind == ImportKind.fullBackup && parsed.backupData != null) {
      final restored = await showModalBottomSheet<RestoredProfileValues>(
        context: context,
        isScrollControlled: true,
        builder: (_) => _BackupRestorePreviewSheet(backup: parsed.backupData!),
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
      _showToast('No active weekly sessions to share yet.');
      return;
    }
    await showDialog<void>(
      context: context,
      builder: (_) => _ExportJsonDialog(
        title: 'Share Weekly Timetable',
        subtitle:
            'Send the raw JSON or tap "Copy w/ Guide" to include import instructions for friends.',
        jsonText: jsonText,
        shareMessageText:
            ImportExportService.buildShareableTimetableMessage(jsonText),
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
            'Save this backup in Drive, Notes, or self-chat to restore offline anytime.',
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
      if (id != null) await NotificationService.instance.cancelTaskReminders(id);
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
                          'Semester ' +
                              _semester.toString() +
                              ' • Edit name, title or sem',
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
                              label: Text(day.toString() + 'd'),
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
                const _SectionHeading(
                  title: 'Universal Timetable Import & Sharing',
                ),
                Card(
                  clipBehavior: Clip.antiAlias,
                  child: Column(
                    children: [
                      ListTile(
                        leading: const Icon(Icons.auto_awesome_outlined),
                        title: const Text(
                          'Copy Smart Prompt (Read First & Ask)',
                        ),
                        subtitle: const Text(
                          'AI reads photo/PDF first, then asks only what\'s needed',
                        ),
                        trailing: const Icon(Icons.chevron_right_rounded),
                        onTap: _copySmartPrompt,
                      ),
                      const Divider(height: 1),
                      ListTile(
                        leading: const Icon(Icons.tune_rounded),
                        title: const Text('Customize & Copy Prompt (Optional)'),
                        subtitle: const Text(
                          'Pre-fill details if you want direct JSON in one go',
                        ),
                        trailing: const Icon(Icons.chevron_right_rounded),
                        onTap: _openCopyPromptSheet,
                      ),
                      const Divider(height: 1),
                      ListTile(
                        leading: const Icon(Icons.file_upload_outlined),
                        title: const Text('Import Timetable / Exam JSON'),
                        subtitle: const Text(
                          'Reads schedule first & flags only real splits/conflicts',
                        ),
                        trailing: const Icon(Icons.chevron_right_rounded),
                        onTap: _openImportJsonFlow,
                      ),
                      const Divider(height: 1),
                      ListTile(
                        leading: const Icon(Icons.share_outlined),
                        title: const Text('Share Weekly Timetable'),
                        subtitle: Text(
                          _stats.activeLectures.toString() +
                              ' active regular session(s) • includes friend guide',
                        ),
                        trailing: const Icon(Icons.chevron_right_rounded),
                        onTap: _exportWeeklyTimetable,
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 16),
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
                              label: _stats.activeLectures.toString() +
                                  ' sessions',
                            ),
                            _CountPill(
                              label: _stats.attendanceRecords.toString() +
                                  ' attendance',
                            ),
                            _CountPill(
                              label:
                                  _stats.monthlyReports.toString() + ' reports',
                            ),
                            _CountPill(
                              label:
                                  _stats.syllabusTopics.toString() + ' topics',
                            ),
                            _CountPill(
                              label: _stats.tasks.toString() + ' tasks',
                            ),
                            _CountPill(
                              label: _stats.focusSessions.toString() + ' focus',
                            ),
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
                    'Study Tracker v1.0.0 • Offline Local Storage',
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

class _GeminiPromptBuilderSheet extends StatefulWidget {
  const _GeminiPromptBuilderSheet();

  @override
  State<_GeminiPromptBuilderSheet> createState() =>
      _GeminiPromptBuilderSheetState();
}

class _GeminiPromptBuilderSheetState extends State<_GeminiPromptBuilderSheet> {
  final _branchController = TextEditingController();
  final _divisionController = TextEditingController();
  final _rollController = TextEditingController();
  final _batchController = TextEditingController();
  final _notesController = TextEditingController();

  @override
  void dispose() {
    _branchController.dispose();
    _divisionController.dispose();
    _rollController.dispose();
    _batchController.dispose();
    _notesController.dispose();
    super.dispose();
  }

  Future<void> _copyAndClose() async {
    final prompt = ImportExportService.buildGeminiPrompt(
      branch: _branchController.text,
      division: _divisionController.text,
      rollNo: _rollController.text,
      batch: _batchController.text,
      notes: _notesController.text,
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
              'Customize Prompt (Optional)',
              style: theme.textTheme.titleMedium?.copyWith(
                fontWeight: FontWeight.w700,
              ),
            ),
            const SizedBox(height: 4),
            Text(
              'Skip this and use "Copy Smart Prompt" if you want the AI to read your photo/PDF first and ask only what is needed.',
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
                      labelText: 'Program / Branch',
                      hintText: 'e.g., CS, MBA, BSc',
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
                      labelText: 'Section / Division',
                      hintText: 'e.g., Sec A',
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
                    controller: _rollController,
                    decoration: InputDecoration(
                      labelText: 'Roll / ID No.',
                      hintText: 'Matches legends',
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(12),
                      ),
                    ),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: TextField(
                    controller: _batchController,
                    decoration: InputDecoration(
                      labelText: 'Group / Batch',
                      hintText: 'e.g., G1, Lab B',
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(12),
                      ),
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 10),
            TextField(
              controller: _notesController,
              maxLines: 2,
              decoration: InputDecoration(
                labelText: 'Electives / 2nd Batch / Extra Notes',
                hintText: 'e.g., 3-part lab G2, 2-part workshop G1',
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(12),
                ),
              ),
            ),
            const SizedBox(height: 14),
            FilledButton.icon(
              onPressed: _copyAndClose,
              icon: const Icon(Icons.content_copy_rounded),
              label: const Text('Copy Custom Prompt'),
            ),
          ],
        ),
      ),
    );
  }
}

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
              'Select Your Program / Section',
              style: theme.textTheme.titleMedium?.copyWith(
                fontWeight: FontWeight.w700,
              ),
            ),
            const SizedBox(height: 4),
            Text(
              'Found ' +
                  options.length.toString() +
                  ' schedules in this file. Choose yours to preview.',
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
                      opt.examRows.isNotEmpty ? 'exam(s)' : 'session(s)';
                  return ListTile(
                    contentPadding: EdgeInsets.zero,
                    leading: const Icon(Icons.account_tree_outlined),
                    title: Text(
                      opt.label,
                      style: const TextStyle(fontWeight: FontWeight.w700),
                    ),
                    subtitle: Text(opt.count.toString() + ' ' + kindWord),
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
            const SizedBox(height: 10),
            Container(
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(
                color: theme.colorScheme.primaryContainer.withOpacity(0.45),
                borderRadius: BorderRadius.circular(10),
              ),
              child: Text(
                'Photo/PDF tip: This app runs offline with no built-in vision AI. Use "Copy Smart Prompt" in Gemini with your timetable photo/PDF, answer only what it asks, then paste the JSON here.',
                style: theme.textTheme.bodySmall?.copyWith(
                  color: theme.colorScheme.onPrimaryContainer,
                ),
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
                hintText: 'Paste JSON or a shared Study Tracker message...',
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
                style: const TextStyle(color: Color(0xFFDC2626), fontSize: 12),
              ),
            ],
            const SizedBox(height: 14),
            FilledButton.icon(
              onPressed: _validateAndContinue,
              icon: const Icon(Icons.analytics_outlined),
              label: const Text('Read & Analyze Schedule'),
            ),
          ],
        ),
      ),
    );
  }
}

class _WeeklyImportPreviewSheet extends StatefulWidget {
  final WeeklyEntryList entries;
  const _WeeklyImportPreviewSheet({required this.entries});

  @override
  State<_WeeklyImportPreviewSheet> createState() =>
      _WeeklyImportPreviewSheetState();
}

class _WeeklyImportPreviewSheetState extends State<_WeeklyImportPreviewSheet> {
  late WeeklyEntryList _editableEntries;
  final SplitGroupMap _splitGroupsMap = {};
  List<_SplitGroup> _splitGroups = [];
  final SplitSelectionMap _selectedBatchByGroupKey = {};
  final EntryKeyMap _entryToGroupKey = {};
  final EntrySet _unlabelledConflictEntries = {};
  StringList _fallbackBatches = [];
  String _selectedFallbackBatch = 'ALL';
  bool _replaceExisting = true;
  bool _importing = false;

  @override
  void initState() {
    super.initState();
    _editableEntries = List<WeeklyImportEntry>.from(widget.entries);
    _rebuildSplitAnalysis();
  }

  void _rebuildSplitAnalysis() {
    ImportExportService.annotateSplitSizes(_editableEntries);
    _splitGroupsMap.clear();
    _entryToGroupKey.clear();
    _unlabelledConflictEntries.clear();

    final n = _editableEntries.length;
    final List<bool> visited = List<bool>.filled(n, false);
    final StringSet allBatches = {};

    for (final e in _editableEntries) {
      if (e.batch.isNotEmpty) allBatches.add(e.batch);
    }

    // Group overlapping slots by their exact split signature (count + batch names)
    for (int i = 0; i < n; i++) {
      if (visited[i]) continue;
      final IntList cluster = [];
      final IntList queue = [i];
      visited[i] = true;

      while (queue.isNotEmpty) {
        final cur = queue.removeLast();
        cluster.add(cur);
        final ce = _editableEntries[cur];
        final cStart = _hhmmToMinutes(ce.startTime);
        final cEnd = _hhmmToMinutes(ce.endTime);

        for (int j = 0; j < n; j++) {
          if (visited[j]) continue;
          final oe = _editableEntries[j];
          if (oe.dayOfWeek != ce.dayOfWeek) continue;
          final oStart = _hhmmToMinutes(oe.startTime);
          final oEnd = _hhmmToMinutes(oe.endTime);
          if (cStart < oEnd && oStart < cEnd) {
            visited[j] = true;
            queue.add(j);
          }
        }
      }

      if (cluster.length >= 2) {
        final StringSet batchSet = {};
        for (final idx in cluster) {
          final b = _editableEntries[idx].batch;
          if (b.isNotEmpty) batchSet.add(b);
        }
        if (batchSet.length >= 2) {
          final sortedBatches = batchSet.toList()..sort();
          final key =
              sortedBatches.length.toString() + '|' + sortedBatches.join(',');
          final group = _splitGroupsMap.putIfAbsent(
            key,
            () => _SplitGroup(
              key: key,
              partCount: sortedBatches.length,
              batches: sortedBatches,
            ),
          );
          for (final idx in cluster) {
            final entry = _editableEntries[idx];
            _entryToGroupKey[entry] = key;
            group.subjects.add(entry.subjectName);
            group.days.add(_shortDay(entry.dayOfWeek));
            group.types.add(entry.sessionType);
          }
        } else {
          for (final idx in cluster) {
            _unlabelledConflictEntries.add(_editableEntries[idx]);
          }
        }
      }
    }

    _splitGroups = _splitGroupsMap.values.toList();
    _splitGroups.sort((a, b) {
      final p = a.partCount.compareTo(b.partCount);
      return p != 0 ? p : a.key.compareTo(b.key);
    });

    _selectedBatchByGroupKey
        .removeWhere((k, _) => !_splitGroupsMap.containsKey(k));
    for (final group in _splitGroups) {
      final prev = _selectedBatchByGroupKey[group.key];
      _selectedBatchByGroupKey[group.key] =
          (prev != null && (prev == 'ALL' || group.batches.contains(prev)))
              ? prev
              : 'ALL';
    }

    _fallbackBatches = allBatches.toList()..sort();
    if (_splitGroups.isNotEmpty || _fallbackBatches.length < 2) {
      _selectedFallbackBatch = 'ALL';
    } else if (_selectedFallbackBatch != 'ALL' &&
        !_fallbackBatches.contains(_selectedFallbackBatch)) {
      _selectedFallbackBatch = 'ALL';
    }
  }

  WeeklyEntryList get _visibleEntries {
    return _editableEntries.where((e) {
      final key = _entryToGroupKey[e];
      if (key != null && _selectedBatchByGroupKey.containsKey(key)) {
        final chosen = _selectedBatchByGroupKey[key] ?? 'ALL';
        if (chosen != 'ALL' && e.batch.isNotEmpty) {
          return e.batch == chosen;
        }
        return true;
      }
      if (_splitGroups.isEmpty &&
          _selectedFallbackBatch != 'ALL' &&
          e.batch.isNotEmpty) {
        return e.batch == _selectedFallbackBatch;
      }
      return true;
    }).toList();
  }

  void _cycleType(WeeklyImportEntry entry) {
    setState(() {
      if (entry.sessionType == 'lecture') {
        entry.sessionType = 'practical';
      } else if (entry.sessionType == 'practical') {
        entry.sessionType = 'tutorial';
      } else {
        entry.sessionType = 'lecture';
      }
      _rebuildSplitAnalysis();
    });
  }

  Color _typeColor(String sessionType, ThemeData theme) {
    if (sessionType == 'practical') return const Color(0xFFD97706);
    if (sessionType == 'tutorial') return const Color(0xFF7C3AED);
    return theme.colorScheme.primary;
  }

  String _typeLabel(String sessionType) {
    if (sessionType == 'practical') return 'PRAC';
    if (sessionType == 'tutorial') return 'TUT';
    return 'LEC';
  }

  Future<void> _apply() async {
    final visible = _visibleEntries;
    if (_importing || visible.isEmpty) return;
    setState(() {
      _importing = true;
    });
    final slots = visible.map((e) => e.toTimetableSlot()).toList();
    final added = await DatabaseHelper.instance.importWeeklyTimetable(
      slots: slots,
      replaceExisting: _replaceExisting,
    );
    if (!mounted) return;
    Navigator.of(context).pop(added);
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final visible = _visibleEntries;
    final daySet = visible.map((e) => e.dayOfWeek).toSet();
    final overlapSlots = ImportExportService.countOverlappingSlots(visible);
    final maxSheetHeight = MediaQuery.of(context).size.height * 0.88;

    int lecCount = 0;
    int pracCount = 0;
    int tutCount = 0;
    for (final e in visible) {
      if (e.sessionType == 'practical') {
        pracCount++;
      } else if (e.sessionType == 'tutorial') {
        tutCount++;
      } else {
        lecCount++;
      }
    }

    int unresolvedGroups = 0;
    for (final g in _splitGroups) {
      if ((_selectedBatchByGroupKey[g.key] ?? 'ALL') == 'ALL') {
        unresolvedGroups++;
      }
    }
    final bool needsAttention =
        unresolvedGroups > 0 || _unlabelledConflictEntries.isNotEmpty || overlapSlots > 0;

    return SafeArea(
      child: ConstrainedBox(
        constraints: BoxConstraints(maxHeight: maxSheetHeight),
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(20, 20, 20, 20),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                'What I Read: Weekly Timetable',
                style: theme.textTheme.titleMedium?.copyWith(
                  fontWeight: FontWeight.w700,
                ),
              ),
              const SizedBox(height: 6),
              Wrap(
                spacing: 6,
                runSpacing: 6,
                children: [
                  _CountPill(label: daySet.length.toString() + ' days'),
                  _CountPill(label: lecCount.toString() + ' lectures'),
                  _CountPill(label: pracCount.toString() + ' practicals'),
                  if (tutCount > 0)
                    _CountPill(label: tutCount.toString() + ' tutorials'),
                ],
              ),
              const SizedBox(height: 10),
              if (_splitGroups.isNotEmpty)
                Container(
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: (needsAttention
                            ? const Color(0xFFF59E0B)
                            : const Color(0xFF16A34A))
                        .withOpacity(0.12),
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        needsAttention
                            ? 'What\'s needed: pick your group for each split below (whole-class lectures stay kept)'
                            : 'All splits resolved — ready to import!',
                        style: TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w700,
                          color: needsAttention
                              ? const Color(0xFFB45309)
                              : const Color(0xFF15803D),
                        ),
                      ),
                      ..._splitGroups.map((group) {
                        final selected =
                            _selectedBatchByGroupKey[group.key] ?? 'ALL';
                        return Padding(
                          padding: const EdgeInsets.only(top: 10),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                group.partCount.toString() +
                                    '-part ' +
                                    group.kindLabel +
                                    ' • ' +
                                    group.dayPreview,
                                style: const TextStyle(
                                  fontSize: 11.5,
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                              Text(
                                'Applies to: ' + group.subjectPreview,
                                style: theme.textTheme.bodySmall?.copyWith(
                                  color: theme.colorScheme.onSurfaceVariant,
                                  fontSize: 11,
                                ),
                              ),
                              const SizedBox(height: 4),
                              Wrap(
                                spacing: 6,
                                runSpacing: 4,
                                children: [
                                  ChoiceChip(
                                    label: const Text('All'),
                                    selected: selected == 'ALL',
                                    visualDensity: VisualDensity.compact,
                                    onSelected: (_) => setState(() {
                                      _selectedBatchByGroupKey[group.key] =
                                          'ALL';
                                    }),
                                  ),
                                  ...group.batches.map((b) {
                                    return ChoiceChip(
                                      label: Text('Group ' + b),
                                      selected: selected == b,
                                      visualDensity: VisualDensity.compact,
                                      onSelected: (_) => setState(() {
                                        _selectedBatchByGroupKey[group.key] = b;
                                      }),
                                    );
                                  }),
                                ],
                              ),
                            ],
                          ),
                        );
                      }),
                    ],
                  ),
                )
              else if (_fallbackBatches.length >= 2)
                Container(
                  padding: const EdgeInsets.all(10),
                  decoration: BoxDecoration(
                    color: const Color(0xFFF59E0B).withOpacity(0.12),
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text(
                        'Multiple group tags found — pick yours (whole-class lectures stay kept):',
                        style: TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w700,
                          color: Color(0xFFB45309),
                        ),
                      ),
                      const SizedBox(height: 6),
                      Wrap(
                        spacing: 6,
                        runSpacing: 4,
                        children: [
                          ChoiceChip(
                            label: const Text('All'),
                            selected: _selectedFallbackBatch == 'ALL',
                            visualDensity: VisualDensity.compact,
                            onSelected: (_) => setState(() {
                              _selectedFallbackBatch = 'ALL';
                            }),
                          ),
                          ..._fallbackBatches.map((b) {
                            return ChoiceChip(
                              label: Text('Group ' + b),
                              selected: _selectedFallbackBatch == b,
                              visualDensity: VisualDensity.compact,
                              onSelected: (_) => setState(() {
                                _selectedFallbackBatch = b;
                              }),
                            );
                          }),
                        ],
                      ),
                    ],
                  ),
                )
              else if (overlapSlots == 0)
                Container(
                  padding: const EdgeInsets.all(10),
                  decoration: BoxDecoration(
                    color: const Color(0xFF16A34A).withOpacity(0.12),
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: const Text(
                    'Clean schedule read — no split batches or overlapping time slots found.',
                    style: TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w700,
                      color: Color(0xFF15803D),
                    ),
                  ),
                ),
              if (_unlabelledConflictEntries.isNotEmpty ||
                  (overlapSlots > 0 && unresolvedGroups == 0)) ...[
                const SizedBox(height: 8),
                Container(
                  padding: const EdgeInsets.all(10),
                  decoration: BoxDecoration(
                    color: const Color(0xFFDC2626).withOpacity(0.1),
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: Text(
                    overlapSlots.toString() +
                        ' time slot(s) still overlap (marked OVERLAP below). Tap × on classes you do not attend.',
                    style: const TextStyle(
                      fontSize: 11.5,
                      fontWeight: FontWeight.w600,
                      color: Color(0xFFB91C1C),
                    ),
                  ),
                ),
              ],
              const SizedBox(height: 10),
              Wrap(
                spacing: 6,
                runSpacing: 6,
                children: [
                  ChoiceChip(
                    label: const Text('Replace Active Schedule'),
                    selected: _replaceExisting,
                    onSelected: (_) => setState(() {
                      _replaceExisting = true;
                    }),
                  ),
                  ChoiceChip(
                    label: const Text('Add Alongside'),
                    selected: !_replaceExisting,
                    onSelected: (_) => setState(() {
                      _replaceExisting = false;
                    }),
                  ),
                ],
              ),
              const SizedBox(height: 6),
              Text(
                'Tap any LEC / PRAC / TUT badge to switch its type, or × to drop a row.',
                style: theme.textTheme.bodySmall?.copyWith(
                  color: theme.colorScheme.onSurfaceVariant,
                ),
              ),
              const SizedBox(height: 8),
              ConstrainedBox(
                constraints: const BoxConstraints(maxHeight: 240),
                child: ListView.separated(
                  shrinkWrap: true,
                  itemCount: visible.length,
                  separatorBuilder: (_, __) => const Divider(height: 1),
                  itemBuilder: (context, index) {
                    final entry = visible[index];
                    final badgeColor = _typeColor(entry.sessionType, theme);
                    final batchNote =
                        entry.batch.isNotEmpty ? ' • Group ' + entry.batch : '';
                    final isUnlabelledOverlap =
                        _unlabelledConflictEntries.contains(entry);
                    final overlapNote = isUnlabelledOverlap
                        ? ' • OVERLAP'
                        : (entry.splitSize >= 2
                            ? ' • ' + entry.splitSize.toString() + '-part'
                            : '');
                    return ListTile(
                      dense: true,
                      contentPadding: EdgeInsets.zero,
                      leading: InkWell(
                        borderRadius: BorderRadius.circular(8),
                        onTap: () => _cycleType(entry),
                        child: Container(
                          width: 48,
                          padding: const EdgeInsets.symmetric(vertical: 5),
                          alignment: Alignment.center,
                          decoration: BoxDecoration(
                            color: badgeColor.withOpacity(0.15),
                            borderRadius: BorderRadius.circular(8),
                            border:
                                Border.all(color: badgeColor.withOpacity(0.5)),
                          ),
                          child: Text(
                            _typeLabel(entry.sessionType),
                            style: TextStyle(
                              fontSize: 10,
                              fontWeight: FontWeight.w800,
                              color: badgeColor,
                            ),
                          ),
                        ),
                      ),
                      title: Text(
                        entry.subjectName,
                        style: const TextStyle(fontWeight: FontWeight.w600),
                      ),
                      subtitle: Text(
                        entry.dayOfWeek +
                            ' • ' +
                            _formatDisplayTime(entry.startTime) +
                            ' – ' +
                            _formatDisplayTime(entry.endTime) +
                            batchNote +
                            overlapNote,
                        style: isUnlabelledOverlap
                            ? const TextStyle(
                                color: Color(0xFFB91C1C),
                                fontWeight: FontWeight.w600,
                              )
                            : null,
                      ),
                      trailing: IconButton(
                        tooltip: 'Remove',
                        visualDensity: VisualDensity.compact,
                        icon: const Icon(Icons.close_rounded, size: 18),
                        onPressed: () => setState(() {
                          _editableEntries.remove(entry);
                          _rebuildSplitAnalysis();
                        }),
                      ),
                    );
                  },
                ),
              ),
              const SizedBox(height: 12),
              FilledButton.icon(
                onPressed: (_importing || visible.isEmpty) ? null : _apply,
                icon: const Icon(Icons.check_rounded),
                label: Text('Import ' + visible.length.toString() + ' Sessions'),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _ExamImportPreviewSheet extends StatefulWidget {
  final ExamList exams;
  const _ExamImportPreviewSheet({required this.exams});

  @override
  State<_ExamImportPreviewSheet> createState() =>
      _ExamImportPreviewSheetState();
}

class _ExamImportPreviewSheetState extends State<_ExamImportPreviewSheet> {
  late ExamList _editableExams;
  final List<String> _examRounds = [];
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
      if (name.isNotEmpty && seen.add(name)) _examRounds.add(name);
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
    final outcome =
        await DatabaseHelper.instance.importExamTimetable(exams: target);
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
              visible.length.toString() +
                  ' exam(s) across ' +
                  distinctDays.toString() +
                  ' date(s). Tap × to remove any entry.',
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
                  'Heads up: ' +
                      _existingAttCount.toString() +
                      ' already-marked session(s) fall on these exam date(s) and will be cleared when marked Exam Day.',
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
                      : exam.examName + ': ' + exam.subjectName;
                  return ListTile(
                    dense: true,
                    contentPadding: EdgeInsets.zero,
                    title: Text(
                      label,
                      style: const TextStyle(fontWeight: FontWeight.w600),
                    ),
                    subtitle: Text(
                      _formatDateLabel(exam.date) +
                          ' • ' +
                          _formatDisplayTime(exam.startTime) +
                          ' – ' +
                          _formatDisplayTime(exam.endTime),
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
              label: Text('Apply ' + visible.length.toString() + ' Exams'),
            ),
          ],
        ),
      ),
    );
  }
}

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
          content: Text('Restore failed: ' + e.toString()),
          behavior: SnackBarBehavior.floating,
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final b = widget.backup;
    final dateText =
        b.exportedAt.length >= 10 ? b.exportedAt.substring(0, 10) : 'Unknown date';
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
              'Backup date: ' +
                  dateText +
                  '. Restoring replaces your current local data and reschedules pending alerts.',
              style: theme.textTheme.bodySmall?.copyWith(
                color: theme.colorScheme.onSurfaceVariant,
              ),
            ),
            const SizedBox(height: 12),
            Wrap(
              spacing: 6,
              runSpacing: 6,
              children: [
                _CountPill(label: b.lectureCount.toString() + ' timetable rows'),
                _CountPill(label: b.attendanceCount.toString() + ' attendance'),
                _CountPill(label: b.reportCount.toString() + ' reports'),
                _CountPill(label: b.syllabusCount.toString() + ' topics'),
                _CountPill(label: b.taskCount.toString() + ' tasks'),
                _CountPill(label: b.focusCount.toString() + ' focus'),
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

class _ExportJsonDialog extends StatelessWidget {
  final String title;
  final String subtitle;
  final String jsonText;
  final String? shareMessageText;

  const _ExportJsonDialog({
    required this.title,
    required this.subtitle,
    required this.jsonText,
    this.shareMessageText,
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
              subtitle + ' (' + kb + ' KB)',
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
        if (shareMessageText != null)
          TextButton(
            onPressed: () async {
              await Clipboard.setData(ClipboardData(text: shareMessageText!));
              if (!context.mounted) return;
              Navigator.pop(context);
              ScaffoldMessenger.of(context).showSnackBar(
                const SnackBar(
                  content: Text('Timetable + friend guide copied!'),
                  behavior: SnackBarBehavior.floating,
                ),
              );
            },
            child: const Text('Copy w/ Guide'),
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
