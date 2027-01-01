import 'package:flutter/material.dart';

import '../data/mu_syllabus_seed.dart';
import '../db/database_helper.dart';
import '../models/study_models.dart';
import '../widgets/circular_gauge.dart';

typedef TopicList = List<SyllabusItem>;

class _ModuleGroup {
  final String moduleName;
  final TopicList topics;

  _ModuleGroup({required this.moduleName, required this.topics});

  int get totalCount => topics.length;
  int get doneCount {
    int count = 0;
    for (final t in topics) {
      if (t.isCompleted) count++;
    }
    return count;
  }

  double get percentage =>
      totalCount == 0 ? 0.0 : (doneCount / totalCount) * 100.0;
}

class _SubjectGroup {
  final String subjectName;
  final String subjectCode;
  final List<_ModuleGroup> modules;

  _SubjectGroup({
    required this.subjectName,
    required this.subjectCode,
    required this.modules,
  });

  int get totalCount {
    int count = 0;
    for (final m in modules) {
      count += m.totalCount;
    }
    return count;
  }

  int get doneCount {
    int count = 0;
    for (final m in modules) {
      count += m.doneCount;
    }
    return count;
  }

  int get pyqCount {
    int count = 0;
    for (final m in modules) {
      for (final t in m.topics) {
        if (t.isPyq) count++;
      }
    }
    return count;
  }

  int get pyqDoneCount {
    int count = 0;
    for (final m in modules) {
      for (final t in m.topics) {
        if (t.isPyq && t.isCompleted) count++;
      }
    }
    return count;
  }

  double get percentage =>
      totalCount == 0 ? 0.0 : (doneCount / totalCount) * 100.0;
}

class SyllabusScreen extends StatefulWidget {
  final int initialSemester;
  final VoidCallback onOpenSettings;

  const SyllabusScreen({
    super.key,
    required this.initialSemester,
    required this.onOpenSettings,
  });

  @override
  State<SyllabusScreen> createState() => _SyllabusScreenState();
}

class _SyllabusScreenState extends State<SyllabusScreen> {
  late int _selectedSemester;
  List<SyllabusItem> _items = [];
  final Set<String> _expandedSubjects = <String>{};
  bool _pyqOnly = false;
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    _selectedSemester =
        (widget.initialSemester >= 1 && widget.initialSemester <= 8)
            ? widget.initialSemester
            : 1;
    _loadSyllabus();
  }

  Future<void> _loadSyllabus({String? expandSubjectName}) async {
    final rows = await DatabaseHelper.instance
        .getSyllabusItemsForSemester(_selectedSemester);
    if (!mounted) return;
    setState(() {
      _items = rows;
      if (expandSubjectName != null && expandSubjectName.trim().isNotEmpty) {
        _expandedSubjects.add(expandSubjectName.trim().toLowerCase());
      }
      _loading = false;
    });
  }

  List<_SubjectGroup> _buildSubjectGroups({required bool filterPyq}) {
    final subMap = <String, _SubjectGroup>{};

    for (final item in _items) {
      if (filterPyq && !item.isPyq) continue;

      final subKey = item.subjectName.trim().toLowerCase();
      var subGroup = subMap[subKey];
      if (subGroup == null) {
        subGroup = _SubjectGroup(
          subjectName: item.subjectName.trim(),
          subjectCode: item.subjectCode.trim().toUpperCase(),
          modules: [],
        );
        subMap[subKey] = subGroup;
      }

      final modKey = item.moduleName.trim().toLowerCase();
      _ModuleGroup? modGroup;
      for (final existingMod in subGroup.modules) {
        if (existingMod.moduleName.trim().toLowerCase() == modKey) {
          modGroup = existingMod;
          break;
        }
      }
      if (modGroup == null) {
        modGroup = _ModuleGroup(
          moduleName: item.moduleName.trim(),
          topics: [],
        );
        subGroup.modules.add(modGroup);
      }
      modGroup.topics.add(item);
    }

    return subMap.values.toList();
  }

  int get _totalTopics => _items.length;

  int get _completedTopics {
    int count = 0;
    for (final item in _items) {
      if (item.isCompleted) count++;
    }
    return count;
  }

  int get _totalPyqs {
    int count = 0;
    for (final item in _items) {
      if (item.isPyq) count++;
    }
    return count;
  }

  int get _donePyqs {
    int count = 0;
    for (final item in _items) {
      if (item.isPyq && item.isCompleted) count++;
    }
    return count;
  }

  double get _overallPercent =>
      _totalTopics == 0 ? 0.0 : (_completedTopics / _totalTopics) * 100.0;

  void _showToast(String message) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(message),
        behavior: SnackBarBehavior.floating,
        duration: const Duration(seconds: 2),
      ),
    );
  }

  Future<void> _openCodeAutoFillSheet() async {
    final addedName = await showModalBottomSheet<String>(
      context: context,
      isScrollControlled: true,
      builder: (_) => _CodeAutoFillSheet(selectedSemester: _selectedSemester),
    );
    if (addedName != null) {
      await _loadSyllabus(
        expandSubjectName: addedName == '__ALL__' ? null : addedName,
      );
      if (!mounted) return;
      _showToast(
        addedName == '__ALL__'
            ? 'Semester $_selectedSemester subjects added — edit anything anytime!'
            : '$addedName added — tap it to view or edit!',
      );
    }
  }

  Future<void> _openAddTopicSheet({
    String initialSubjectName = '',
    String initialSubjectCode = '',
    String initialModuleName = '',
  }) async {
    final savedName = await showModalBottomSheet<String>(
      context: context,
      isScrollControlled: true,
      builder: (_) => _TopicFormSheet(
        title: initialSubjectName.isEmpty ? 'Add Subject & Topic' : 'Add Topic',
        semester: _selectedSemester,
        initialSubjectName: initialSubjectName,
        initialSubjectCode: initialSubjectCode,
        initialModuleName: initialModuleName,
      ),
    );
    if (savedName != null) {
      await _loadSyllabus(expandSubjectName: savedName);
      if (!mounted) return;
      _showToast('Topic added');
    }
  }

  Future<void> _openEditTopicSheet(SyllabusItem item) async {
    final savedName = await showModalBottomSheet<String>(
      context: context,
      isScrollControlled: true,
      builder: (_) => _TopicFormSheet(
        title: 'Edit Topic',
        semester: _selectedSemester,
        editingItem: item,
        initialSubjectName: item.subjectName,
        initialSubjectCode: item.subjectCode,
        initialModuleName: item.moduleName,
      ),
    );
    if (savedName != null) {
      await _loadSyllabus(expandSubjectName: savedName);
      if (!mounted) return;
      _showToast(savedName == '__DELETED__' ? 'Topic deleted' : 'Topic updated');
    }
  }

  Future<void> _openEditSubjectSheet(_SubjectGroup subject) async {
    final newName = await showModalBottomSheet<String>(
      context: context,
      isScrollControlled: true,
      builder: (_) => _SubjectEditSheet(
        semester: _selectedSemester,
        oldName: subject.subjectName,
        oldCode: subject.subjectCode,
      ),
    );
    if (newName != null && newName.isNotEmpty) {
      _expandedSubjects.remove(subject.subjectName.trim().toLowerCase());
      await _loadSyllabus(expandSubjectName: newName);
      if (!mounted) return;
      _showToast('Subject updated');
    }
  }

  Future<void> _confirmDeleteSubject(_SubjectGroup subject) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: Text('Delete ${subject.subjectName}?'),
        content: Text(
          'This removes all ${subject.totalCount} topic(s) under this subject from Semester $_selectedSemester.',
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
            child: const Text('Delete'),
          ),
        ],
      ),
    );
    if (confirmed != true) return;
    await DatabaseHelper.instance.deleteSyllabusSubject(
      semester: _selectedSemester,
      subjectName: subject.subjectName,
    );
    _expandedSubjects.remove(subject.subjectName.trim().toLowerCase());
    await _loadSyllabus();
    if (!mounted) return;
    _showToast('Subject deleted');
  }

  Future<void> _openRenameModuleSheet(
    _SubjectGroup subject,
    _ModuleGroup module,
  ) async {
    final renamed = await showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      builder: (_) => _ModuleRenameSheet(
        semester: _selectedSemester,
        subjectName: subject.subjectName,
        oldModuleName: module.moduleName,
      ),
    );
    if (renamed == true) {
      await _loadSyllabus(expandSubjectName: subject.subjectName);
      if (!mounted) return;
      _showToast('Module renamed');
    }
  }

  Future<void> _confirmDeleteModule(
    _SubjectGroup subject,
    _ModuleGroup module,
  ) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Delete module?'),
        content: Text(
          'Remove "${module.moduleName}" and its ${module.totalCount} topic(s)?',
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
            child: const Text('Delete'),
          ),
        ],
      ),
    );
    if (confirmed != true) return;
    await DatabaseHelper.instance.deleteSyllabusModule(
      semester: _selectedSemester,
      subjectName: subject.subjectName,
      moduleName: module.moduleName,
    );
    await _loadSyllabus(expandSubjectName: subject.subjectName);
    if (!mounted) return;
    _showToast('Module deleted');
  }

  Future<void> _toggleCompleted(SyllabusItem item) async {
    final id = item.id;
    if (id == null) return;
    await DatabaseHelper.instance.toggleSyllabusCompleted(id, !item.isCompleted);
    await _loadSyllabus();
  }

  Future<void> _togglePyq(SyllabusItem item) async {
    final id = item.id;
    if (id == null) return;
    await DatabaseHelper.instance.toggleSyllabusPyq(id, !item.isPyq);
    await _loadSyllabus();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final subjects = _buildSubjectGroups(filterPyq: _pyqOnly);
    final semTemplates = MuSyllabusSeed.coursesForSemester(_selectedSemester);

    return Scaffold(
      appBar: AppBar(
        title: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(
              'Syllabus',
              style: TextStyle(fontWeight: FontWeight.w700),
            ),
            Text(
              'Semester $_selectedSemester • Editable & Offline',
              style: theme.textTheme.bodySmall?.copyWith(
                color: theme.colorScheme.onSurfaceVariant,
              ),
            ),
          ],
        ),
        actions: [
          IconButton(
            tooltip: 'Add by Course Code',
            onPressed: _openCodeAutoFillSheet,
            icon: const Icon(Icons.auto_fix_high_rounded),
          ),
          IconButton(
            tooltip: 'Add Subject / Topic',
            onPressed: () => _openAddTopicSheet(),
            icon: const Icon(Icons.add_rounded),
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
              onRefresh: _loadSyllabus,
              child: ListView(
                padding: const EdgeInsets.fromLTRB(16, 8, 16, 28),
                children: [
                  // Semester Selector (Sem 1 - Sem 8)
                  SizedBox(
                    height: 38,
                    child: ListView.separated(
                      scrollDirection: Axis.horizontal,
                      itemCount: 8,
                      separatorBuilder: (_, __) => const SizedBox(width: 6),
                      itemBuilder: (context, index) {
                        final sem = index + 1;
                        return ChoiceChip(
                          label: Text('Sem $sem'),
                          selected: _selectedSemester == sem,
                          onSelected: (_) {
                            setState(() {
                              _selectedSemester = sem;
                              _pyqOnly = false;
                              _loading = true;
                            });
                            _loadSyllabus();
                          },
                        );
                      },
                    ),
                  ),
                  const SizedBox(height: 12),

                  // Overview Card (Progress Gauge + PYQ Filter)
                  Card(
                    child: Padding(
                      padding: const EdgeInsets.all(16),
                      child: Row(
                        children: [
                          CircularGauge(
                            percentage: _overallPercent,
                            size: 68,
                            strokeWidth: 7,
                            color: theme.colorScheme.primary,
                          ),
                          const SizedBox(width: 16),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  'Semester $_selectedSemester Progress',
                                  style: theme.textTheme.titleSmall?.copyWith(
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                                const SizedBox(height: 4),
                                Text(
                                  '$_completedTopics / $_totalTopics topics done',
                                  style: theme.textTheme.bodySmall?.copyWith(
                                    color: theme.colorScheme.onSurfaceVariant,
                                  ),
                                ),
                                const SizedBox(height: 2),
                                Text(
                                  'PYQ tagged: $_donePyqs / $_totalPyqs done',
                                  style: theme.textTheme.labelSmall?.copyWith(
                                    color: const Color(0xFFD97706),
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(height: 10),

                  // Quick Action Strip: Auto-Fill by Code | PYQ Filter
                  Row(
                    children: [
                      Expanded(
                        child: FilledButton.tonalIcon(
                          onPressed: _openCodeAutoFillSheet,
                          icon: const Icon(Icons.auto_fix_high_rounded, size: 18),
                          label: const Text('Course Code Auto-Fill'),
                        ),
                      ),
                      const SizedBox(width: 8),
                      FilterChip(
                        avatar: Icon(
                          _pyqOnly
                              ? Icons.star_rounded
                              : Icons.star_outline_rounded,
                          size: 16,
                          color: const Color(0xFFD97706),
                        ),
                        label: const Text('PYQ Only'),
                        selected: _pyqOnly,
                        onSelected: (selected) {
                          setState(() {
                            _pyqOnly = selected;
                          });
                        },
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),

                  // Subject Tree or Empty State
                  if (_items.isEmpty)
                    Card(
                      child: Padding(
                        padding: const EdgeInsets.all(20),
                        child: Column(
                          children: [
                            Icon(
                              Icons.menu_book_outlined,
                              size: 44,
                              color: theme.colorScheme.primary,
                            ),
                            const SizedBox(height: 10),
                            Text(
                              'No syllabus added for Semester $_selectedSemester yet',
                              style: theme.textTheme.titleSmall?.copyWith(
                                fontWeight: FontWeight.w700,
                              ),
                              textAlign: TextAlign.center,
                            ),
                            const SizedBox(height: 6),
                            Text(
                              semTemplates.isNotEmpty
                                  ? 'Use a course code (like ${semTemplates.first.code}) to auto-fill MU NEP-2020 modules, or add your own subjects. You can edit everything after adding.'
                                  : 'Tap "Add Subject" to build your syllabus tree manually, and edit any topic anytime.',
                              style: theme.textTheme.bodySmall?.copyWith(
                                color: theme.colorScheme.onSurfaceVariant,
                              ),
                              textAlign: TextAlign.center,
                            ),
                            const SizedBox(height: 16),
                            Wrap(
                              spacing: 8,
                              runSpacing: 8,
                              alignment: WrapAlignment.center,
                              children: [
                                if (semTemplates.isNotEmpty)
                                  FilledButton.icon(
                                    onPressed: _openCodeAutoFillSheet,
                                    icon: const Icon(
                                      Icons.auto_fix_high_rounded,
                                      size: 18,
                                    ),
                                    label: const Text('Fill by Code'),
                                  ),
                                OutlinedButton.icon(
                                  onPressed: () => _openAddTopicSheet(),
                                  icon: const Icon(Icons.add_rounded, size: 18),
                                  label: const Text('Add Manually'),
                                ),
                              ],
                            ),
                          ],
                        ),
                      ),
                    )
                  else if (subjects.isEmpty && _pyqOnly)
                    Card(
                      child: Padding(
                        padding: const EdgeInsets.all(20),
                        child: Column(
                          children: [
                            const Icon(
                              Icons.star_outline_rounded,
                              size: 38,
                              color: Color(0xFFD97706),
                            ),
                            const SizedBox(height: 8),
                            Text(
                              'No PYQ topics tagged yet',
                              style: theme.textTheme.titleSmall?.copyWith(
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                            const SizedBox(height: 4),
                            Text(
                              'Turn off "PYQ Only" and tap the PYQ button beside any important topic.',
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
                    ...subjects.map((subject) {
                      final key = subject.subjectName.trim().toLowerCase();
                      final isExpanded = _expandedSubjects.contains(key);
                      final subColor = subject.percentage >= 75
                          ? const Color(0xFF16A34A)
                          : theme.colorScheme.primary;

                      return Card(
                        margin: const EdgeInsets.only(bottom: 12),
                        clipBehavior: Clip.antiAlias,
                        child: Column(
                          children: [
                            InkWell(
                              onTap: () {
                                setState(() {
                                  if (isExpanded) {
                                    _expandedSubjects.remove(key);
                                  } else {
                                    _expandedSubjects.add(key);
                                  }
                                });
                              },
                              child: Padding(
                                padding: const EdgeInsets.fromLTRB(14, 14, 6, 14),
                                child: Row(
                                  children: [
                                    CircularGauge(
                                      percentage: subject.percentage,
                                      size: 52,
                                      strokeWidth: 5.5,
                                      color: subColor,
                                    ),
                                    const SizedBox(width: 12),
                                    Expanded(
                                      child: Column(
                                        crossAxisAlignment:
                                            CrossAxisAlignment.start,
                                        children: [
                                          Row(
                                            children: [
                                              Expanded(
                                                child: Text(
                                                  subject.subjectName,
                                                  maxLines: 2,
                                                  overflow:
                                                      TextOverflow.ellipsis,
                                                  style: theme
                                                      .textTheme.titleSmall
                                                      ?.copyWith(
                                                    fontWeight: FontWeight.w700,
                                                  ),
                                                ),
                                              ),
                                              if (subject
                                                  .subjectCode.isNotEmpty)
                                                Container(
                                                  margin: const EdgeInsets.only(
                                                    left: 6,
                                                  ),
                                                  padding: const EdgeInsets
                                                      .symmetric(
                                                    horizontal: 6,
                                                    vertical: 2,
                                                  ),
                                                  decoration: BoxDecoration(
                                                    color: theme.colorScheme
                                                        .primaryContainer
                                                        .withOpacity(0.7),
                                                    borderRadius:
                                                        BorderRadius.circular(
                                                      8,
                                                    ),
                                                  ),
                                                  child: Text(
                                                    subject.subjectCode,
                                                    style: TextStyle(
                                                      fontSize: 10,
                                                      fontWeight:
                                                          FontWeight.w700,
                                                      color: theme.colorScheme
                                                          .onPrimaryContainer,
                                                    ),
                                                  ),
                                                ),
                                            ],
                                          ),
                                          const SizedBox(height: 3),
                                          Text(
                                            '${subject.doneCount}/${subject.totalCount} topics • ${subject.pyqCount} PYQ',
                                            style: theme.textTheme.bodySmall
                                                ?.copyWith(
                                              color: theme.colorScheme
                                                  .onSurfaceVariant,
                                            ),
                                          ),
                                        ],
                                      ),
                                    ),
                                    AnimatedRotation(
                                      turns: isExpanded ? 0.5 : 0.0,
                                      duration:
                                          const Duration(milliseconds: 220),
                                      child: const Icon(
                                        Icons.expand_more_rounded,
                                      ),
                                    ),
                                    PopupMenuButton<String>(
                                      tooltip: 'Subject options',
                                      onSelected: (value) {
                                        if (value == 'add') {
                                          _openAddTopicSheet(
                                            initialSubjectName:
                                                subject.subjectName,
                                            initialSubjectCode:
                                                subject.subjectCode,
                                          );
                                        } else if (value == 'edit') {
                                          _openEditSubjectSheet(subject);
                                        } else if (value == 'delete') {
                                          _confirmDeleteSubject(subject);
                                        }
                                      },
                                      itemBuilder: (context) => const [
                                        PopupMenuItem<String>(
                                          value: 'add',
                                          child: Text('Add Module / Topic'),
                                        ),
                                        PopupMenuItem<String>(
                                          value: 'edit',
                                          child: Text('Edit Name / Code'),
                                        ),
                                        PopupMenuItem<String>(
                                          value: 'delete',
                                          child: Text('Delete Subject'),
                                        ),
                                      ],
                                    ),
                                  ],
                                ),
                              ),
                            ),
                            AnimatedSize(
                              duration: const Duration(milliseconds: 250),
                              curve: Curves.easeOutCubic,
                              child: isExpanded
                                  ? Column(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.stretch,
                                      children: [
                                        const Divider(height: 1),
                                        ...subject.modules.map((module) {
                                          return _buildModuleBlock(
                                            theme,
                                            subject,
                                            module,
                                          );
                                        }),
                                        Padding(
                                          padding: const EdgeInsets.fromLTRB(
                                            14,
                                            2,
                                            14,
                                            12,
                                          ),
                                          child: Align(
                                            alignment: Alignment.centerLeft,
                                            child: TextButton.icon(
                                              style: TextButton.styleFrom(
                                                visualDensity:
                                                    VisualDensity.compact,
                                              ),
                                              onPressed: () =>
                                                  _openAddTopicSheet(
                                                initialSubjectName:
                                                    subject.subjectName,
                                                initialSubjectCode:
                                                    subject.subjectCode,
                                              ),
                                              icon: const Icon(
                                                Icons.add_rounded,
                                                size: 16,
                                              ),
                                              label: const Text(
                                                'Add Module or Topic',
                                              ),
                                            ),
                                          ),
                                        ),
                                      ],
                                    )
                                  : const SizedBox.shrink(),
                            ),
                          ],
                        ),
                      );
                    }),
                ],
              ),
            ),
    );
  }

  Widget _buildModuleBlock(
    ThemeData theme,
    _SubjectGroup subject,
    _ModuleGroup module,
  ) {
    final modColor = module.percentage >= 100
        ? const Color(0xFF16A34A)
        : theme.colorScheme.primary;

    return Padding(
      padding: const EdgeInsets.fromLTRB(14, 12, 8, 6),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  module.moduleName,
                  style: theme.textTheme.labelLarge?.copyWith(
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
              Text(
                '${module.doneCount}/${module.totalCount}',
                style: theme.textTheme.labelSmall?.copyWith(
                  color: modColor,
                  fontWeight: FontWeight.w700,
                ),
              ),
              PopupMenuButton<String>(
                icon: const Icon(Icons.more_vert_rounded, size: 18),
                tooltip: 'Module options',
                padding: EdgeInsets.zero,
                onSelected: (value) {
                  if (value == 'add') {
                    _openAddTopicSheet(
                      initialSubjectName: subject.subjectName,
                      initialSubjectCode: subject.subjectCode,
                      initialModuleName: module.moduleName,
                    );
                  } else if (value == 'rename') {
                    _openRenameModuleSheet(subject, module);
                  } else if (value == 'delete') {
                    _confirmDeleteModule(subject, module);
                  }
                },
                itemBuilder: (context) => const [
                  PopupMenuItem<String>(
                    value: 'add',
                    child: Text('Add Topic'),
                  ),
                  PopupMenuItem<String>(
                    value: 'rename',
                    child: Text('Rename Module'),
                  ),
                  PopupMenuItem<String>(
                    value: 'delete',
                    child: Text('Delete Module'),
                  ),
                ],
              ),
            ],
          ),
          const SizedBox(height: 4),
          Padding(
            padding: const EdgeInsets.only(right: 12),
            child: ClipRRect(
              borderRadius: BorderRadius.circular(8),
              child: LinearProgressIndicator(
                value: (module.percentage / 100.0).clamp(0.0, 1.0),
                minHeight: 5,
                backgroundColor: modColor.withOpacity(0.14),
                valueColor: AlwaysStoppedAnimation<Color>(modColor),
              ),
            ),
          ),
          const SizedBox(height: 6),
          ...module.topics.map((topic) {
            return InkWell(
              borderRadius: BorderRadius.circular(10),
              onTap: () => _toggleCompleted(topic),
              child: Padding(
                padding: const EdgeInsets.symmetric(vertical: 6, horizontal: 2),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.center,
                  children: [
                    Icon(
                      topic.isCompleted
                          ? Icons.check_box_rounded
                          : Icons.check_box_outline_blank_rounded,
                      size: 20,
                      color: topic.isCompleted
                          ? const Color(0xFF16A34A)
                          : theme.colorScheme.onSurfaceVariant,
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        topic.topicTitle,
                        style: theme.textTheme.bodySmall?.copyWith(
                          decoration: topic.isCompleted
                              ? TextDecoration.lineThrough
                              : TextDecoration.none,
                          color: topic.isCompleted
                              ? theme.colorScheme.onSurfaceVariant
                              : theme.colorScheme.onSurface,
                        ),
                      ),
                    ),
                    const SizedBox(width: 6),
                    InkWell(
                      borderRadius: BorderRadius.circular(8),
                      onTap: () => _togglePyq(topic),
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 7,
                          vertical: 3,
                        ),
                        decoration: BoxDecoration(
                          color: topic.isPyq
                              ? const Color(0xFFF59E0B).withOpacity(0.2)
                              : theme.colorScheme.surfaceContainerHighest
                                  .withOpacity(0.55),
                          borderRadius: BorderRadius.circular(8),
                          border: Border.all(
                            color: topic.isPyq
                                ? const Color(0xFFD97706)
                                : Colors.transparent,
                          ),
                        ),
                        child: Text(
                          'PYQ',
                          style: TextStyle(
                            fontSize: 10,
                            fontWeight: FontWeight.w700,
                            color: topic.isPyq
                                ? const Color(0xFFB45309)
                                : theme.colorScheme.onSurfaceVariant,
                          ),
                        ),
                      ),
                    ),
                    IconButton(
                      tooltip: 'Edit topic',
                      visualDensity: VisualDensity.compact,
                      padding: EdgeInsets.zero,
                      constraints: const BoxConstraints(
                        minWidth: 32,
                        minHeight: 32,
                      ),
                      onPressed: () => _openEditTopicSheet(topic),
                      icon: Icon(
                        Icons.edit_outlined,
                        size: 16,
                        color: theme.colorScheme.onSurfaceVariant,
                      ),
                    ),
                  ],
                ),
              ),
            );
          }),
        ],
      ),
    );
  }
}

// ---- Optional Course Code Auto-Fill Sheet ----
class _CodeAutoFillSheet extends StatefulWidget {
  final int selectedSemester;

  const _CodeAutoFillSheet({required this.selectedSemester});

  @override
  State<_CodeAutoFillSheet> createState() => _CodeAutoFillSheetState();
}

class _CodeAutoFillSheetState extends State<_CodeAutoFillSheet> {
  final _codeController = TextEditingController();
  String? _errorText;
  bool _saving = false;

  @override
  void dispose() {
    _codeController.dispose();
    super.dispose();
  }

  Future<void> _applyCode(String rawCode) async {
    if (_saving) return;
    final course = MuSyllabusSeed.findByCode(rawCode);
    if (course == null) {
      setState(() {
        _errorText =
            'Code not found in MU FE templates. Try BSC101, BSC102, VSEC102, BSC201, PCC2011 — or add manually.';
      });
      return;
    }

    setState(() {
      _saving = true;
      _errorText = null;
    });

    final items = MuSyllabusSeed.toSyllabusItems(
      course,
      targetSemester: widget.selectedSemester,
    );
    await DatabaseHelper.instance.insertSyllabusBatch(items);

    if (!mounted) return;
    Navigator.of(context).pop(course.name);
  }

  Future<void> _applyAllForSemester() async {
    if (_saving) return;
    final courses = MuSyllabusSeed.coursesForSemester(widget.selectedSemester);
    if (courses.isEmpty) return;

    setState(() {
      _saving = true;
      _errorText = null;
    });

    final allItems = <SyllabusItem>[];
    for (final c in courses) {
      allItems.addAll(
        MuSyllabusSeed.toSyllabusItems(
          c,
          targetSemester: widget.selectedSemester,
        ),
      );
    }
    await DatabaseHelper.instance.insertSyllabusBatch(allItems);

    if (!mounted) return;
    Navigator.of(context).pop('__ALL__');
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final bottomInset = MediaQuery.of(context).viewInsets.bottom;
    final semCourses =
        MuSyllabusSeed.coursesForSemester(widget.selectedSemester);

    return Padding(
      padding: EdgeInsets.fromLTRB(20, 20, 20, 20 + bottomInset),
      child: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              'Auto-Fill by Course Code',
              style: theme.textTheme.titleMedium?.copyWith(
                fontWeight: FontWeight.w700,
              ),
            ),
            const SizedBox(height: 4),
            Text(
              'Optional shortcut for MU NEP-2020 (Sem ${widget.selectedSemester}). After applying, you can edit, rename, add, or delete any subject, module, or topic.',
              style: theme.textTheme.bodySmall?.copyWith(
                color: theme.colorScheme.onSurfaceVariant,
              ),
            ),
            const SizedBox(height: 14),
            Row(
              children: [
                Expanded(
                  child: TextField(
                    controller: _codeController,
                    textCapitalization: TextCapitalization.characters,
                    decoration: InputDecoration(
                      labelText: 'Course Code',
                      hintText: 'e.g., BSC101',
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
                ),
                const SizedBox(width: 10),
                FilledButton(
                  onPressed: _saving
                      ? null
                      : () => _applyCode(_codeController.text),
                  child: const Padding(
                    padding: EdgeInsets.symmetric(vertical: 12),
                    child: Text('Apply'),
                  ),
                ),
              ],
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
            if (semCourses.isNotEmpty) ...[
              const SizedBox(height: 14),
              Text(
                'Sem ${widget.selectedSemester} quick codes (tap to apply):',
                style: theme.textTheme.labelMedium?.copyWith(
                  fontWeight: FontWeight.w600,
                ),
              ),
              const SizedBox(height: 8),
              Wrap(
                spacing: 6,
                runSpacing: 6,
                children: semCourses.map((course) {
                  return ActionChip(
                    label: Text('${course.code} • ${course.name}'),
                    onPressed: _saving ? null : () => _applyCode(course.code),
                  );
                }).toList(),
              ),
              const SizedBox(height: 14),
              FilledButton.tonalIcon(
                onPressed: _saving ? null : _applyAllForSemester,
                icon: const Icon(Icons.playlist_add_check_rounded),
                label: Text(
                  'Fill All ${semCourses.length} Sem ${widget.selectedSemester} Subjects',
                ),
              ),
            ] else ...[
              const SizedBox(height: 12),
              Text(
                'Built-in templates currently cover Sem 1 & Sem 2 (MU NEP-2020). You can still type a Sem 1/2 code above to pull it here, or add subjects manually.',
                style: theme.textTheme.bodySmall?.copyWith(
                  color: theme.colorScheme.onSurfaceVariant,
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

// ---- Add / Edit Topic Form Sheet ----
class _TopicFormSheet extends StatefulWidget {
  final String title;
  final int semester;
  final SyllabusItem? editingItem;
  final String initialSubjectName;
  final String initialSubjectCode;
  final String initialModuleName;

  const _TopicFormSheet({
    required this.title,
    required this.semester,
    this.editingItem,
    this.initialSubjectName = '',
    this.initialSubjectCode = '',
    this.initialModuleName = '',
  });

  @override
  State<_TopicFormSheet> createState() => _TopicFormSheetState();
}

class _TopicFormSheetState extends State<_TopicFormSheet> {
  final _formKey = GlobalKey<FormState>();
  late final TextEditingController _subjectController;
  late final TextEditingController _codeController;
  late final TextEditingController _moduleController;
  late final TextEditingController _topicController;
  late bool _isCompleted;
  late bool _isPyq;
  bool _saving = false;

  @override
  void initState() {
    super.initState();
    final edit = widget.editingItem;
    _subjectController = TextEditingController(
      text: edit?.subjectName ?? widget.initialSubjectName,
    );
    _codeController = TextEditingController(
      text: edit?.subjectCode ?? widget.initialSubjectCode,
    );
    _moduleController = TextEditingController(
      text: edit?.moduleName ?? widget.initialModuleName,
    );
    _topicController = TextEditingController(text: edit?.topicTitle ?? '');
    _isCompleted = edit?.isCompleted ?? false;
    _isPyq = edit?.isPyq ?? false;
  }

  @override
  void dispose() {
    _subjectController.dispose();
    _codeController.dispose();
    _moduleController.dispose();
    _topicController.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    if (!_formKey.currentState!.validate() || _saving) return;
    setState(() {
      _saving = true;
    });

    final subjectName = _subjectController.text.trim();
    final subjectCode = _codeController.text.trim().toUpperCase();
    final moduleName = _moduleController.text.trim();
    final topicTitle = _topicController.text.trim();

    final item = SyllabusItem(
      id: widget.editingItem?.id,
      semester: widget.semester,
      subjectCode: subjectCode,
      subjectName: subjectName,
      moduleName: moduleName,
      topicTitle: topicTitle,
      isCompleted: _isCompleted,
      isPyq: _isPyq,
    );

    if (widget.editingItem != null) {
      await DatabaseHelper.instance.updateSyllabusItem(item);
    } else {
      await DatabaseHelper.instance.insertSyllabusItem(item);
    }

    if (!mounted) return;
    Navigator.of(context).pop(subjectName);
  }

  Future<void> _deleteTopic() async {
    final id = widget.editingItem?.id;
    if (id == null || _saving) return;
    setState(() {
      _saving = true;
    });
    await DatabaseHelper.instance.deleteSyllabusItem(id);
    if (!mounted) return;
    Navigator.of(context).pop('__DELETED__');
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
              const SizedBox(height: 12),
              TextFormField(
                controller: _subjectController,
                textCapitalization: TextCapitalization.words,
                decoration: InputDecoration(
                  labelText: 'Subject Name',
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(12),
                  ),
                ),
                validator: (v) => (v == null || v.trim().isEmpty)
                    ? 'Enter subject name'
                    : null,
              ),
              const SizedBox(height: 10),
              TextFormField(
                controller: _codeController,
                textCapitalization: TextCapitalization.characters,
                decoration: InputDecoration(
                  labelText: 'Course Code (optional)',
                  hintText: 'Leave blank if not needed',
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(12),
                  ),
                ),
              ),
              const SizedBox(height: 10),
              TextFormField(
                controller: _moduleController,
                textCapitalization: TextCapitalization.sentences,
                decoration: InputDecoration(
                  labelText: 'Module Name',
                  hintText: 'e.g., Module 1: Complex Numbers',
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(12),
                  ),
                ),
                validator: (v) => (v == null || v.trim().isEmpty)
                    ? 'Enter module name'
                    : null,
              ),
              const SizedBox(height: 10),
              TextFormField(
                controller: _topicController,
                textCapitalization: TextCapitalization.sentences,
                decoration: InputDecoration(
                  labelText: 'Topic Title',
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(12),
                  ),
                ),
                validator: (v) => (v == null || v.trim().isEmpty)
                    ? 'Enter topic title'
                    : null,
              ),
              const SizedBox(height: 8),
              Row(
                children: [
                  Expanded(
                    child: CheckboxListTile(
                      contentPadding: EdgeInsets.zero,
                      dense: true,
                      title: const Text('Completed'),
                      value: _isCompleted,
                      onChanged: (v) {
                        setState(() {
                          _isCompleted = v ?? false;
                        });
                      },
                    ),
                  ),
                  Expanded(
                    child: CheckboxListTile(
                      contentPadding: EdgeInsets.zero,
                      dense: true,
                      title: const Text('PYQ Topic'),
                      value: _isPyq,
                      onChanged: (v) {
                        setState(() {
                          _isPyq = v ?? false;
                        });
                      },
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 10),
              Row(
                children: [
                  if (widget.editingItem != null) ...[
                    OutlinedButton.icon(
                      style: OutlinedButton.styleFrom(
                        foregroundColor: const Color(0xFFDC2626),
                      ),
                      onPressed: _saving ? null : _deleteTopic,
                      icon: const Icon(Icons.delete_outline_rounded, size: 18),
                      label: const Text('Delete'),
                    ),
                    const SizedBox(width: 10),
                  ],
                  Expanded(
                    child: FilledButton.icon(
                      onPressed: _saving ? null : _save,
                      icon: const Icon(Icons.check_rounded),
                      label: const Text('Save Topic'),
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

// ---- Edit Subject Name / Optional Code Sheet ----
class _SubjectEditSheet extends StatefulWidget {
  final int semester;
  final String oldName;
  final String oldCode;

  const _SubjectEditSheet({
    required this.semester,
    required this.oldName,
    required this.oldCode,
  });

  @override
  State<_SubjectEditSheet> createState() => _SubjectEditSheetState();
}

class _SubjectEditSheetState extends State<_SubjectEditSheet> {
  final _formKey = GlobalKey<FormState>();
  late final TextEditingController _nameController;
  late final TextEditingController _codeController;
  bool _saving = false;

  @override
  void initState() {
    super.initState();
    _nameController = TextEditingController(text: widget.oldName);
    _codeController = TextEditingController(text: widget.oldCode);
  }

  @override
  void dispose() {
    _nameController.dispose();
    _codeController.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    if (!_formKey.currentState!.validate() || _saving) return;
    setState(() {
      _saving = true;
    });

    final newName = _nameController.text.trim();
    final newCode = _codeController.text.trim().toUpperCase();
    await DatabaseHelper.instance.renameSyllabusSubject(
      semester: widget.semester,
      oldName: widget.oldName,
      newName: newName,
      newCode: newCode,
    );

    if (!mounted) return;
    Navigator.of(context).pop(newName);
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final bottomInset = MediaQuery.of(context).viewInsets.bottom;

    return Padding(
      padding: EdgeInsets.fromLTRB(20, 20, 20, 20 + bottomInset),
      child: Form(
        key: _formKey,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              'Edit Subject',
              style: theme.textTheme.titleMedium?.copyWith(
                fontWeight: FontWeight.w700,
              ),
            ),
            const SizedBox(height: 12),
            TextFormField(
              controller: _nameController,
              textCapitalization: TextCapitalization.words,
              decoration: InputDecoration(
                labelText: 'Subject Name',
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(12),
                ),
              ),
              validator: (v) =>
                  (v == null || v.trim().isEmpty) ? 'Enter subject name' : null,
            ),
            const SizedBox(height: 10),
            TextFormField(
              controller: _codeController,
              textCapitalization: TextCapitalization.characters,
              decoration: InputDecoration(
                labelText: 'Course Code (optional)',
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(12),
                ),
              ),
            ),
            const SizedBox(height: 16),
            FilledButton.icon(
              onPressed: _saving ? null : _save,
              icon: const Icon(Icons.check_rounded),
              label: const Text('Save Changes'),
            ),
          ],
        ),
      ),
    );
  }
}

// ---- Rename Module Sheet ----
class _ModuleRenameSheet extends StatefulWidget {
  final int semester;
  final String subjectName;
  final String oldModuleName;

  const _ModuleRenameSheet({
    required this.semester,
    required this.subjectName,
    required this.oldModuleName,
  });

  @override
  State<_ModuleRenameSheet> createState() => _ModuleRenameSheetState();
}

class _ModuleRenameSheetState extends State<_ModuleRenameSheet> {
  final _formKey = GlobalKey<FormState>();
  late final TextEditingController _moduleController;
  bool _saving = false;

  @override
  void initState() {
    super.initState();
    _moduleController = TextEditingController(text: widget.oldModuleName);
  }

  @override
  void dispose() {
    _moduleController.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    if (!_formKey.currentState!.validate() || _saving) return;
    setState(() {
      _saving = true;
    });

    await DatabaseHelper.instance.renameSyllabusModule(
      semester: widget.semester,
      subjectName: widget.subjectName,
      oldModuleName: widget.oldModuleName,
      newModuleName: _moduleController.text.trim(),
    );

    if (!mounted) return;
    Navigator.of(context).pop(true);
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final bottomInset = MediaQuery.of(context).viewInsets.bottom;

    return Padding(
      padding: EdgeInsets.fromLTRB(20, 20, 20, 20 + bottomInset),
      child: Form(
        key: _formKey,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              'Rename Module',
              style: theme.textTheme.titleMedium?.copyWith(
                fontWeight: FontWeight.w700,
              ),
            ),
            const SizedBox(height: 12),
            TextFormField(
              controller: _moduleController,
              textCapitalization: TextCapitalization.sentences,
              decoration: InputDecoration(
                labelText: 'Module Name',
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(12),
                ),
              ),
              validator: (v) =>
                  (v == null || v.trim().isEmpty) ? 'Enter module name' : null,
            ),
            const SizedBox(height: 16),
            FilledButton.icon(
              onPressed: _saving ? null : _save,
              icon: const Icon(Icons.check_rounded),
              label: const Text('Save Module Name'),
            ),
          ],
        ),
      ),
    );
  }
}
