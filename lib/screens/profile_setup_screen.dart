import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

class ProfileSetupScreen extends StatefulWidget {
  final bool isEditMode;
  final String initialName;
  final String initialPrefix;
  final int initialSemester;
  final void Function(String name, String prefix, int semester) onSaved;

  const ProfileSetupScreen({
    super.key,
    this.isEditMode = false,
    this.initialName = '',
    this.initialPrefix = '',
    this.initialSemester = 1,
    required this.onSaved,
  });

  @override
  State<ProfileSetupScreen> createState() => _ProfileSetupScreenState();
}

class _ProfileSetupScreenState extends State<ProfileSetupScreen> {
  static const List> _prefixOptions = [
    {'label': 'Mr', 'value': 'Mr'},
    {'label': 'Mrs', 'value': 'Mrs'},
    {'label': 'Ms', 'value': 'Ms'},
    {'label': 'None', 'value': ''},
  ];

  final GlobalKey<FormState> _formKey = GlobalKey<FormState>();
  late final TextEditingController _nameController;
  late String _selectedPrefix;
  late int _selectedSemester;
  bool _saving = false;

  @override
  void initState() {
    super.initState();
    _nameController = TextEditingController(text: widget.initialName);
    _selectedPrefix = widget.initialPrefix;
    _selectedSemester = widget.initialSemester.clamp(1, 8);
  }

  @override
  void dispose() {
    _nameController.dispose();
    super.dispose();
  }

  String get _previewGreeting {
    final String name = _nameController.text.trim();
    final String displayName = name.isEmpty ? 'Your Name' : name;
    if (_selectedPrefix.isEmpty) {
      return 'Hello $displayName';
    }
    return 'Hello $_selectedPrefix $displayName';
  }

  Future<void> _saveProfile() async {
    if (!_formKey.currentState!.validate() || _saving) return;

    setState(() {
      _saving = true;
    });

    final String cleanName = _nameController.text.trim();
    final SharedPreferences prefs = await SharedPreferences.getInstance();
    await prefs.setString('user_name', cleanName);
    await prefs.setString('greeting_prefix', _selectedPrefix);
    await prefs.setInt('semester', _selectedSemester);
    await prefs.setBool('profile_setup_done', true);

    if (!mounted) return;
    setState(() {
      _saving = false;
    });
    widget.onSaved(cleanName, _selectedPrefix, _selectedSemester);
  }

  @override
  Widget build(BuildContext context) {
    final ThemeData theme = Theme.of(context);

    return Scaffold(
      appBar: widget.isEditMode
          ? AppBar(
              title: const Text('Edit Profile'),
            )
          : null,
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(24),
          child: Form(
            key: _formKey,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                if (!widget.isEditMode) ...[
                  const SizedBox(height: 16),
                  Align(
                    alignment: Alignment.centerLeft,
                    child: Container(
                      padding: const EdgeInsets.all(14),
                      decoration: BoxDecoration(
                        color: theme.colorScheme.primaryContainer,
                        borderRadius: BorderRadius.circular(18),
                      ),
                      child: Icon(
                        Icons.school_rounded,
                        size: 32,
                        color: theme.colorScheme.onPrimaryContainer,
                      ),
                    ),
                  ),
                  const SizedBox(height: 20),
                  Text(
                    'Welcome to Study Tracker',
                    style: theme.textTheme.headlineSmall?.copyWith(
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  const SizedBox(height: 6),
                  Text(
                    'Add your name, title, and semester to personalize your app.',
                    style: theme.textTheme.bodyMedium?.copyWith(
                      color: theme.colorScheme.onSurfaceVariant,
                    ),
                  ),
                  const SizedBox(height: 24),
                ],

                // Live Greeting Preview
                Card(
                  child: Padding(
                    padding: const EdgeInsets.all(16),
                    child: Row(
                      children: [
                        Icon(
                          Icons.waving_hand_rounded,
                          color: theme.colorScheme.primary,
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                'Greeting preview',
                                style: theme.textTheme.labelSmall?.copyWith(
                                  color: theme.colorScheme.onSurfaceVariant,
                                ),
                              ),
                              const SizedBox(height: 2),
                              Text(
                                _previewGreeting,
                                style: theme.textTheme.titleMedium?.copyWith(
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
                const SizedBox(height: 20),

                // Title / Gender Prefix Chips
                Text(
                  'Title (optional)',
                  style: theme.textTheme.labelLarge?.copyWith(
                    fontWeight: FontWeight.w600,
                  ),
                ),
                const SizedBox(height: 8),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: _prefixOptions.map((Map<String, String> option) {
                    final String label = option['label'] ?? '';
                    final String value = option['value'] ?? '';
                    final bool isSelected = _selectedPrefix == value;
                    return ChoiceChip(
                      label: Text(label),
                      selected: isSelected,
                      onSelected: (bool selected) {
                        if (selected) {
                          setState(() {
                            _selectedPrefix = value;
                          });
                        }
                      },
                    );
                  }).toList(),
                ),
                const SizedBox(height: 20),

                // Name Input
                TextFormField(
                  controller: _nameController,
                  textCapitalization: TextCapitalization.words,
                  decoration: InputDecoration(
                    labelText: 'Your Name',
                    hintText: 'Enter your name',
                    prefixIcon: const Icon(Icons.person_outline_rounded),
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(14),
                    ),
                  ),
                  onChanged: (_) => setState(() {}),
                  validator: (String? value) {
                    if (value == null || value.trim().isEmpty) {
                      return 'Please enter your name';
                    }
                    return null;
                  },
                ),
                const SizedBox(height: 20),

                // Semester Dropdown (Sem 1 - Sem 8)
                DropdownButtonFormField<int>(
                  value: _selectedSemester,
                  decoration: InputDecoration(
                    labelText: 'Semester',
                    prefixIcon: const Icon(Icons.calendar_today_outlined),
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(14),
                    ),
                  ),
                  items: List<DropdownMenuItem<int>>.generate(
                    8,
                    (int index) {
                      final int sem = index + 1;
                      return DropdownMenuItem<int>(
                        value: sem,
                        child: Text('Semester $sem'),
                      );
                    },
                  ),
                  onChanged: (int? value) {
                    if (value != null) {
                      setState(() {
                        _selectedSemester = value;
                      });
                    }
                  },
                ),
                const SizedBox(height: 28),

                // Save Button
                FilledButton.icon(
                  onPressed: _saving ? null : _saveProfile,
                  icon: Icon(
                    widget.isEditMode
                        ? Icons.check_rounded
                        : Icons.arrow_forward_rounded,
                  ),
                  label: Padding(
                    padding: const EdgeInsets.symmetric(vertical: 14),
                    child: Text(
                      widget.isEditMode ? 'Save Changes' : 'Get Started',
                      style: const TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
