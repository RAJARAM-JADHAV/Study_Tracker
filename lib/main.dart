import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'screens/profile_setup_screen.dart';
import 'services/notification_service.dart';
import 'theme/app_theme.dart';
import 'widgets/bottom_nav_shell.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await NotificationService.instance.init();

  final prefs = await SharedPreferences.getInstance();
  final isDark = prefs.getBool('is_dark_mode') ?? false;
  final profileDone = prefs.getBool('profile_setup_done') ?? false;
  final userName = prefs.getString('user_name') ?? '';
  final greetingPrefix = prefs.getString('greeting_prefix') ?? '';
  final semester = prefs.getInt('semester') ?? 1;

  runApp(
    StudyTrackerApp(
      initialDarkMode: isDark,
      initialProfileDone: profileDone,
      initialUserName: userName,
      initialGreetingPrefix: greetingPrefix,
      initialSemester: semester,
    ),
  );
}

class StudyTrackerApp extends StatefulWidget {
  final bool initialDarkMode;
  final bool initialProfileDone;
  final String initialUserName;
  final String initialGreetingPrefix;
  final int initialSemester;

  const StudyTrackerApp({
    super.key,
    required this.initialDarkMode,
    this.initialProfileDone = false,
    this.initialUserName = '',
    this.initialGreetingPrefix = '',
    this.initialSemester = 1,
  });

  @override
  State<StudyTrackerApp> createState() => _StudyTrackerAppState();
}

class _StudyTrackerAppState extends State<StudyTrackerApp> {
  late bool _isDarkMode;
  late bool _profileDone;
  late String _userName;
  late String _greetingPrefix;
  late int _semester;

  @override
  void initState() {
    super.initState();
    _isDarkMode = widget.initialDarkMode;
    _profileDone = widget.initialProfileDone;
    _userName = widget.initialUserName;
    _greetingPrefix = widget.initialGreetingPrefix;
    _semester = widget.initialSemester;
  }

  Future<void> _toggleTheme() async {
    final prefs = await SharedPreferences.getInstance();
    setState(() {
      _isDarkMode = !_isDarkMode;
    });
    await prefs.setBool('is_dark_mode', _isDarkMode);
  }

  void _handleProfileUpdated(String name, String prefix, int semester) {
    setState(() {
      _userName = name;
      _greetingPrefix = prefix;
      _semester = semester;
      _profileDone = true;
    });
  }

  void _handleRestoreApplied(
    String name,
    String prefix,
    int semester,
    bool isDarkMode,
  ) {
    setState(() {
      _userName = name;
      _greetingPrefix = prefix;
      _semester = semester;
      _isDarkMode = isDarkMode;
      _profileDone = name.trim().isNotEmpty;
    });
  }

  void _handleAppReset() {
    setState(() {
      _isDarkMode = false;
      _profileDone = false;
      _userName = '';
      _greetingPrefix = '';
      _semester = 1;
    });
  }

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Study Tracker',
      debugShowCheckedModeBanner: false,
      theme: AppTheme.lightTheme(),
      darkTheme: AppTheme.darkTheme(),
      themeMode: _isDarkMode ? ThemeMode.dark : ThemeMode.light,
      home: AnimatedSwitcher(
        duration: const Duration(milliseconds: 300),
        child: _profileDone
            ? BottomNavShell(
                key: const ValueKey<String>('main_shell'),
                userName: _userName,
                greetingPrefix: _greetingPrefix,
                semester: _semester,
                isDarkMode: _isDarkMode,
                onToggleTheme: _toggleTheme,
                onProfileUpdated: _handleProfileUpdated,
                onRestoreApplied: _handleRestoreApplied,
                onAppReset: _handleAppReset,
              )
            : ProfileSetupScreen(
                key: const ValueKey<String>('profile_setup'),
                onSaved: _handleProfileUpdated,
              ),
      ),
    );
  }
}
