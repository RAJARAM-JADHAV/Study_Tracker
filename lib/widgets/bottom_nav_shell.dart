import 'package:flutter/material.dart';

import '../screens/attendance_screen.dart';
import '../screens/focus_screen.dart';
import '../screens/home_screen.dart';
import '../screens/settings_screen.dart';
import '../screens/syllabus_screen.dart';
import '../screens/tasks_screen.dart';

class BottomNavShell extends StatefulWidget {
  final String userName;
  final String greetingPrefix;
  final int semester;
  final bool isDarkMode;
  final VoidCallback onToggleTheme;
  final void Function(String name, String prefix, int semester) onProfileUpdated;
  final void Function(
    String name,
    String prefix,
    int semester,
    bool isDarkMode,
  ) onRestoreApplied;
  final VoidCallback onAppReset;

  const BottomNavShell({
    super.key,
    required this.userName,
    required this.greetingPrefix,
    required this.semester,
    required this.isDarkMode,
    required this.onToggleTheme,
    required this.onProfileUpdated,
    required this.onRestoreApplied,
    required this.onAppReset,
  });

  @override
  State<BottomNavShell> createState() => _BottomNavShellState();
}

class _BottomNavShellState extends State<BottomNavShell> {
  int _selectedIndex = 0;
  int _refreshEpoch = 0;

  void _bumpRefresh() {
    setState(() {
      _refreshEpoch++;
    });
  }

  void _openSettingsScreen() {
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => SettingsScreen(
          userName: widget.userName,
          greetingPrefix: widget.greetingPrefix,
          semester: widget.semester,
          isDarkMode: widget.isDarkMode,
          onToggleTheme: widget.onToggleTheme,
          onProfileUpdated: widget.onProfileUpdated,
          onDataChanged: _bumpRefresh,
          onRestoreApplied: (name, prefix, semester, isDarkMode) {
            widget.onRestoreApplied(name, prefix, semester, isDarkMode);
            _bumpRefresh();
          },
          onAppReset: widget.onAppReset,
        ),
      ),
    );
  }

  Widget _buildTab(int index) {
    switch (index) {
      case 0:
        return HomeScreen(
          userName: widget.userName,
          greetingPrefix: widget.greetingPrefix,
          semester: widget.semester,
          onOpenSettings: _openSettingsScreen,
          onOpenTab: (int tabIndex) {
            setState(() {
              _selectedIndex = tabIndex;
            });
          },
        );
      case 1:
        return AttendanceScreen(onOpenSettings: _openSettingsScreen);
      case 2:
        return SyllabusScreen(
          initialSemester: widget.semester,
          onOpenSettings: _openSettingsScreen,
        );
      case 3:
        return TasksScreen(onOpenSettings: _openSettingsScreen);
      case 4:
      default:
        return FocusScreen(onOpenSettings: _openSettingsScreen);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: AnimatedSwitcher(
        duration: const Duration(milliseconds: 250),
        child: KeyedSubtree(
          key: ValueKey<String>('${_selectedIndex}_$_refreshEpoch'),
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
