import 'package:material_ui/material_ui.dart';

import 'auth_service.dart';

const _profileNavy = Color(0xFF14243A);
const _profileMuted = Color(0xFF778393);
const _profileBlue = Color(0xFF4169A8);

class PersonalProfileScreen extends StatefulWidget {
  final Map<String, dynamic> user;
  final ValueChanged<Map<String, dynamic>> onSaved;

  const PersonalProfileScreen({
    super.key,
    required this.user,
    required this.onSaved,
  });

  @override
  State<PersonalProfileScreen> createState() => _PersonalProfileScreenState();
}

class _PersonalProfileScreenState extends State<PersonalProfileScreen> {
  final _formKey = GlobalKey<FormState>();
  final _collegeController = TextEditingController();
  String? _course;
  String? _year;
  String? _role;
  bool? _experience;
  final Set<String> _skills = {};
  bool _saving = false;
  String? _error;

  static const _courses = [
    'CSE', 'CSE (AI&ML)', 'ISE', 'ECE', 'EEE',
    'Mechanical', 'Civil', 'Other',
  ];
  static const _years = [
    '1st year', '2nd year', '3rd year', '4th year', 'Other',
  ];
  static const _availableSkills = [
    'Python', 'C', 'C++', 'Java', 'Dart', 'Flutter', 'HTML/CSS',
    'JavaScript', 'SQL', 'Machine Learning', 'UI/UX', 'Research',
    'Communication', 'Project Management', 'Other',
  ];

  @override
  void dispose() {
    _collegeController.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    if (!_formKey.currentState!.validate()) return;
    if (_experience == null || _role == null) {
      setState(() => _error = 'Please answer the remaining questions.');
      return;
    }
    setState(() {
      _saving = true;
      _error = null;
    });
    try {
      final profile = await AuthService.saveUserProfile(
        course: _course!,
        studyYear: _year!,
        college: _collegeController.text,
        hasProjectExperience: _experience!,
        skills: _skills.toList(),
        preferredProjectRole: _role!,
      );
      if (!mounted) return;
      widget.onSaved(profile);
    } catch (error) {
      if (!mounted) return;
      setState(() => _error = error.toString().replaceFirst('Exception: ', ''));
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final name = widget.user['full_name']?.toString() ?? '';
    final email = widget.user['email']?.toString() ?? '';
    return Scaffold(
      backgroundColor: const Color(0xFFF5F6F3),
      appBar: AppBar(
        automaticallyImplyLeading: false,
        backgroundColor: const Color(0xFFF5F6F3),
        foregroundColor: _profileNavy,
        elevation: 0,
        title: const Text('Your personal profile', style: TextStyle(fontWeight: FontWeight.bold)),
        actions: [
          TextButton(
            onPressed: _saving ? null : () async {
              await AuthService.logout();
              if (context.mounted) Navigator.of(context).pushAndRemoveUntil(
                MaterialPageRoute(builder: (_) => const _ProfileSignOutScreen()),
                (_) => false,
              );
            },
            child: const Text('Sign out'),
          ),
        ],
      ),
      body: SafeArea(
        child: Form(
          key: _formKey,
          child: ListView(
            padding: const EdgeInsets.fromLTRB(22, 8, 22, 28),
            children: [
              const Text('A little about you', style: TextStyle(color: _profileNavy, fontSize: 27, fontWeight: FontWeight.bold)),
              const SizedBox(height: 7),
              const Text('This helps ProjectShield understand your academic background and skills.', style: TextStyle(color: _profileMuted, height: 1.5)),
              const SizedBox(height: 23),
              _question(1, 'What should we call you?'),
              _readOnlyValue(name, Icons.person_outline),
              const SizedBox(height: 18),
              _question(2, 'What is your email address?'),
              _readOnlyValue(email, Icons.email_outlined),
              const SizedBox(height: 18),
              _question(3, 'What are you studying?'),
              DropdownButtonFormField<String>(
                initialValue: _course,
                decoration: _decoration('Select your course'),
                items: _courses.map((v) => DropdownMenuItem(value: v, child: Text(v))).toList(),
                onChanged: (v) => setState(() => _course = v),
                validator: (v) => v == null ? 'Please select your course' : null,
              ),
              const SizedBox(height: 18),
              _question(4, 'Which year are you studying in?'),
              DropdownButtonFormField<String>(
                initialValue: _year,
                decoration: _decoration('Select your year'),
                items: _years.map((v) => DropdownMenuItem(value: v, child: Text(v))).toList(),
                onChanged: (v) => setState(() => _year = v),
                validator: (v) => v == null ? 'Please select your study year' : null,
              ),
              const SizedBox(height: 18),
              _question(5, 'Which college do you study at?'),
              TextFormField(
                controller: _collegeController,
                textCapitalization: TextCapitalization.words,
                decoration: _decoration('Enter your college name'),
                validator: (v) => v == null || v.trim().isEmpty ? 'Please enter your college name' : null,
              ),
              const SizedBox(height: 18),
              _question(6, 'Have you worked on projects before?'),
              _choiceRow(
                selected: _experience == true,
                label: 'Yes',
                onTap: () => setState(() => _experience = true),
              ),
              _choiceRow(
                selected: _experience == false,
                label: 'No',
                onTap: () => setState(() => _experience = false),
              ),
              const SizedBox(height: 18),
              _question(7, 'What skills do you know?'),
              const Text('Select all that apply.', style: TextStyle(color: _profileMuted, fontSize: 12)),
              const SizedBox(height: 8),
              Wrap(
                spacing: 8,
                runSpacing: 7,
                children: _availableSkills.map((skill) {
                  final selected = _skills.contains(skill);
                  return FilterChip(
                    label: Text(skill),
                    selected: selected,
                    onSelected: (value) => setState(() {
                      if (value) {
                        _skills.add(skill);
                      } else {
                        _skills.remove(skill);
                      }
                    }),
                    selectedColor: const Color(0xFFDCE8F7),
                    checkmarkColor: _profileBlue,
                  );
                }).toList(),
              ),
              const SizedBox(height: 18),
              _question(8, 'What is your preferred role in a project?'),
              _choiceRow(
                selected: _role == 'Leader',
                label: 'Leader',
                onTap: () => setState(() => _role = 'Leader'),
              ),
              _choiceRow(
                selected: _role == 'Team member',
                label: 'Team member',
                onTap: () => setState(() => _role = 'Team member'),
              ),
              const SizedBox(height: 13),
              if (_error != null) ...[
                Text(_error!, style: const TextStyle(color: Color(0xFFC75D57), fontSize: 13)),
                const SizedBox(height: 12),
              ],
              SizedBox(
                height: 52,
                child: ElevatedButton(
                  onPressed: _saving ? null : _save,
                  style: ElevatedButton.styleFrom(
                    backgroundColor: _profileNavy,
                    foregroundColor: Colors.white,
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                  ),
                  child: _saving
                      ? const SizedBox(width: 21, height: 21, child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white))
                      : const Text('Save profile and continue', style: TextStyle(fontWeight: FontWeight.bold)),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _question(int number, String title) => Padding(
    padding: const EdgeInsets.only(bottom: 9),
    child: Text('$number. $title', style: const TextStyle(color: _profileNavy, fontWeight: FontWeight.w700, fontSize: 14)),
  );

  Widget _readOnlyValue(String value, IconData icon) => Container(
    padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 16),
    decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(11), border: Border.all(color: const Color(0xFFE1E5E9))),
    child: Row(children: [Icon(icon, color: _profileMuted, size: 19), const SizedBox(width: 11), Expanded(child: Text(value, style: const TextStyle(color: _profileNavy)))]),
  );

  Widget _choiceRow({required bool selected, required String label, required VoidCallback onTap}) => Padding(
    padding: const EdgeInsets.only(bottom: 8),
    child: InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(10),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 13),
        decoration: BoxDecoration(
          color: selected ? const Color(0xFFE8F0FA) : Colors.white,
          borderRadius: BorderRadius.circular(10),
          border: Border.all(color: selected ? _profileBlue : const Color(0xFFE1E5E9), width: selected ? 1.5 : 1),
        ),
        child: Row(children: [
          Icon(selected ? Icons.radio_button_checked : Icons.radio_button_off, color: selected ? _profileBlue : _profileMuted, size: 19),
          const SizedBox(width: 10),
          Text(label, style: const TextStyle(color: _profileNavy)),
        ]),
      ),
    ),
  );

  InputDecoration _decoration(String hint) => InputDecoration(
    hintText: hint,
    hintStyle: const TextStyle(color: _profileMuted, fontSize: 13),
    filled: true,
    fillColor: Colors.white,
    contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 16),
    border: OutlineInputBorder(borderRadius: BorderRadius.circular(11), borderSide: const BorderSide(color: Color(0xFFE1E5E9))),
    enabledBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(11), borderSide: const BorderSide(color: Color(0xFFE1E5E9))),
    focusedBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(11), borderSide: const BorderSide(color: _profileBlue, width: 1.5)),
  );
}

class _ProfileSignOutScreen extends StatelessWidget {
  const _ProfileSignOutScreen();

  @override
  Widget build(BuildContext context) => const Scaffold(
    body: Center(child: Text('You have signed out. Reopen ProjectShield to sign in.')),
  );
}
