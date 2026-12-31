import 'package:flutter/material.dart';

import '../screens/home_screen.dart';
import '../screens/profile_setup_screen.dart';

class BottomNavShell extends StatefulWidget {
  final String userName;
  final String greetingPrefix;
  final int semester;
  final bool isDarkMode;
  final VoidCallback onToggleTheme;
  final void Function(String name, String prefix, int semester) onProfileUpdated;

  const BottomNavShell({
    super.key,
    required this.userName,
    required this.greetingPrefix,
    required this.semester,
    required this.isDarkMode,
    required this.onToggleTheme,
    required this.onProfileUpdated,
  });

  @override
  State<BottomNavShell> createState() => _BottomNavShellState();
}

class _BottomNavShellState extends State<BottomNavShell> {
  int _selectedIndex = 0;

  String get _displayGreeting {
    final String name = widget.userName.trim().isEmpty
        ? 'Student'
        : widget.userName.trim();
    final String prefix = widget.greetingPrefix.trim();
    return prefix.isEmpty ? name : '$prefix $name';
  }

  void _openEditProfile() {
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (BuildContext routeContext) => ProfileSetupScreen(
          isEditMode: true,
          initialName: widget.userName,
          initialPrefix: widget.greetingPrefix,
          initialSemester: widget.semester,
          onSaved: (String name, String prefix, int semester) {
            widget.onProfileUpdated(name, prefix, semester);
            if (routeContext.mounted && Navigator.of(routeContext).canPop()) {
              Navigator.of(routeContext).pop();
            }
          },
        ),
      ),
    );
  }

  void _openSettingsSheet() {
    showModalBottomSheet<void>(
      context: context,
      builder: (BuildContext sheetContext) {
        final ThemeData theme = Theme.of(sheetContext);
        return SafeArea(
          child: Padding(
            padding: const EdgeInsets.all(20),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Settings',
                  style: theme.textTheme.titleMedium?.copyWith(
                    fontWeight: FontWeight.w700,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  '$_displayGreeting • Semester ${widget.semester}',
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: theme.colorScheme.onSurfaceVariant,
                  ),
                ),
                const SizedBox(height: 12),
                ListTile(
                  contentPadding: EdgeInsets.zero,
                  leading: const Icon(Icons.person_outline_rounded),
                  title: const Text('Edit Name, Title & Semester'),
                  subtitle: const Text('Change Mr / Mrs / Ms / None or sem'),
                  trailing: const Icon(Icons.chevron_right_rounded),
                  onTap: () {
                    Navigator.pop(sheetContext);
                    _openEditProfile();
                  },
                ),
                ListTile(
                  contentPadding: EdgeInsets.zero,
                  leading: Icon(
                    widget.isDarkMode
                        ? Icons.dark_mode_outlined
                        : Icons.light_mode_outlined,
                  ),
                  title: Text(
                    widget.isDarkMode
                        ? 'Switch to Light Theme'
                        : 'Switch to Dark Theme',
                  ),
                  onTap: () {
                    widget.onToggleTheme();
                    Navigator.pop(sheetContext);
                  },
                ),
                const SizedBox(height: 4),
                Text(
                  'Backup, restore & timetable import/export coming in Milestone 6.',
                  style: theme.textTheme.labelSmall?.copyWith(
                    color: theme.colorScheme.onSurfaceVariant,
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  Widget _buildTab(int index) {
    switch (index) {
      case 0:
        return HomeScreen(
          userName: widget.userName,
          greetingPrefix: widget.greetingPrefix,
          semester: widget.semester,
          onOpenSettings: _openSettingsSheet,
        );
      case 1:
        return _PlaceholderTab(
          icon: Icons.event_available_outlined,
          title: 'Attendance Tracker',
          subtitle: 'Coming in Milestone 3',
          onOpenSettings: _openSettingsSheet,
        );
      case 2:
        return _PlaceholderTab(
          icon: Icons.menu_book_outlined,
          title: 'Syllabus & PYQ Tracker',
          subtitle: 'Coming in Milestone 4',
          onOpenSettings: _openSettingsSheet,
        );
      case 3:
        return _PlaceholderTab(
          icon: Icons.task_alt_outlined,
          title: 'Tasks & Assignments',
          subtitle: 'Coming in Milestone 5',
          onOpenSettings: _openSettingsSheet,
        );
      case 4:
      default:
        return _PlaceholderTab(
          icon: Icons.timer_outlined,
          title: 'Focus Hours',
          subtitle: 'Coming in Milestone 5',
          onOpenSettings: _openSettingsSheet,
        );
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: AnimatedSwitcher(
        duration: const Duration(milliseconds: 250),
        child: KeyedSubtree(
          key: ValueKey<int>(_selectedIndex),
          child: _buildTab(_selectedIndex),
        ),
      ),
      bottomNavigationBar: NavigationBar(
        selectedIndex: _selectedIndex,
        onDestinationSelected: (int index) {
          setState(() {
            _selectedIndex = index;
          });
        },
        destinations: const [
          NavigationDestination(
            icon: Icon(Icons.home_outlined),
            selectedIcon: Icon(Icons.home_rounded),
            label: 'Home',
          ),
          NavigationDestination(
            icon: Icon(Icons.event_available_outlined),
            selectedIcon: Icon(Icons.event_available_rounded),
            label: 'Att',
          ),
          NavigationDestination(
            icon: Icon(Icons.menu_book_outlined),
            selectedIcon: Icon(Icons.menu_book_rounded),
            label: 'Syllabus',
          ),
          NavigationDestination(
            icon: Icon(Icons.task_alt_outlined),
            selectedIcon: Icon(Icons.task_alt_rounded),
            label: 'Task',
          ),
          NavigationDestination(
            icon: Icon(Icons.timer_outlined),
            selectedIcon: Icon(Icons.timer_rounded),
            label: 'Focus',
          ),
        ],
      ),
    );
  }
}

class _PlaceholderTab extends StatelessWidget {
  final IconData icon;
  final String title;
  final String subtitle;
  final VoidCallback onOpenSettings;

  const _PlaceholderTab({
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.onOpenSettings,
  });

  @override
  Widget build(BuildContext context) {
    final ThemeData theme = Theme.of(context);
    return Scaffold(
      appBar: AppBar(
        title: Text(title),
        actions: [
          IconButton(
            tooltip: 'Settings',
            onPressed: onOpenSettings,
            icon: const Icon(Icons.settings_outlined),
          ),
        ],
      ),
      body: Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, size: 56, color: theme.colorScheme.primary),
            const SizedBox(height: 12),
            Text(
              title,
              style: theme.textTheme.titleMedium?.copyWith(
                fontWeight: FontWeight.w700,
              ),
            ),
            const SizedBox(height: 4),
            Text(
              subtitle,
              style: theme.textTheme.bodySmall?.copyWith(
                color: theme.colorScheme.onSurfaceVariant,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
