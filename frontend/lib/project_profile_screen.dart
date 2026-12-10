import 'adaptive_questionnaire_screen.dart';

import 'package:material_ui/material_ui.dart';

import 'project_api.dart';

class ProjectProfileScreen extends StatefulWidget {
  final int projectId;

  const ProjectProfileScreen({super.key, required this.projectId});

  @override
  State<ProjectProfileScreen> createState() => _ProjectProfileScreenState();
}

class _ProjectProfileScreenState extends State<ProjectProfileScreen> {
  static const Color navy = Color(0xFF14243A);
  static const Color background = Color(0xFFF5F6F3);

  final _formKey = GlobalKey<FormState>();

  final _ideaController = TextEditingController();
  final _domainController = TextEditingController();
  final _typeController = TextEditingController();
  final _objectivesController = TextEditingController();
  final _requirementsController = TextEditingController();
  final _resourcesController = TextEditingController();
  final _feasibilityController = TextEditingController();
  final _risksController = TextEditingController();
  final _outcomesController = TextEditingController();

  int _currentStep = 0;

  bool _loading = true;
  bool _saving = false;
  String? _error;

  double _completeness = 0;
  Map<String, dynamic> _existingMlFeatures = {};

  @override
  void initState() {
    super.initState();
    _loadProfile();
  }

  @override
  void dispose() {
    _ideaController.dispose();
    _domainController.dispose();
    _typeController.dispose();
    _objectivesController.dispose();
    _requirementsController.dispose();
    _resourcesController.dispose();
    _feasibilityController.dispose();
    _risksController.dispose();
    _outcomesController.dispose();
    super.dispose();
  }

  String _text(dynamic value) {
    if (value == null) return '';

    if (value is List) {
      return value.map((item) => item.toString()).join('\n');
    }

    if (value is Map) {
      return value.entries
          .map((entry) => '${entry.key}: ${entry.value}')
          .join('\n');
    }

    return value.toString();
  }

  List<String> _toList(String value) {
    return value
        .split('\n')
        .map((item) => item.trim())
        .where((item) => item.isNotEmpty)
        .toList();
  }

  double _toDouble(dynamic value) {
    if (value is num) return value.toDouble();
    return double.tryParse(value?.toString() ?? '') ?? 0;
  }

  Future<void> _loadProfile() async {
    if (!mounted) return;

    setState(() {
      _loading = true;
      _error = null;
    });

    try {
      final results = await Future.wait([
        ProjectApi.getProjectProfile(widget.projectId),
        ProjectApi.getProjectCompleteness(widget.projectId),
      ]);

      final profile = results[0];
      final completeness = results[1];

      if (!mounted) return;

      _ideaController.text = _text(profile['idea']);
      _domainController.text = _text(profile['domain']);
      _typeController.text = _text(profile['project_type']);

      _objectivesController.text = _text(profile['objectives']);

      _requirementsController.text = _text(profile['requirements']);

      _resourcesController.text = _text(profile['resources']);

      _feasibilityController.text = _text(profile['feasibility']);

      _risksController.text = _text(profile['risks']);

      _outcomesController.text = _text(profile['expected_outcomes']);

      final features = profile['ml_features'];

      _existingMlFeatures = features is Map
          ? Map<String, dynamic>.from(features)
          : {};

      setState(() {
        _completeness = _toDouble(completeness['information_completeness']);
        _loading = false;
      });
    } catch (e) {
      if (!mounted) return;

      setState(() {
        _error = e.toString();
        _loading = false;
      });
    }
  }

  void _showMessage(String message, {bool error = false}) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(message),
        backgroundColor: error ? Colors.red : Colors.green,
      ),
    );
  }

  Future<void> _saveProfile() async {
    if (!_formKey.currentState!.validate()) return;

    setState(() => _saving = true);

    try {
      await ProjectApi.saveProjectProfile(
        projectId: widget.projectId,
        profile: {
          'idea': _ideaController.text.trim(),
          'domain': _domainController.text.trim(),
          'project_type': _typeController.text.trim(),
          'objectives': _toList(_objectivesController.text),
          'requirements': _toList(_requirementsController.text),
          'resources': _toList(_resourcesController.text),
          'feasibility': _toList(_feasibilityController.text),
          'risks': _toList(_risksController.text),
          'expected_outcomes': _toList(_outcomesController.text),
          'ml_features': _existingMlFeatures,
        },
      );
      final completeness = await ProjectApi.getProjectCompleteness(
        widget.projectId,
      );

      if (!mounted) return;

      setState(() {
        _completeness = _toDouble(completeness['information_completeness']);
      });

      _showMessage('Project profile saved successfully.');
    } catch (e) {
      if (!mounted) return;
      _showMessage(e.toString(), error: true);
    } finally {
      if (mounted) {
        setState(() => _saving = false);
      }
    }
  }

  Future<void> _openAdaptiveQuestionnaire() async {
    if (_saving) return;

    // Save the basic profile before generating domain-specific questions.
    if (!_formKey.currentState!.validate()) {
      _showMessage(
        'Please enter the required project details first.',
        error: true,
      );
      return;
    }

    setState(() => _saving = true);

    try {
      await ProjectApi.saveProjectProfile(
        projectId: widget.projectId,
        profile: {
          'idea': _ideaController.text.trim(),
          'domain': _domainController.text.trim(),
          'project_type': _typeController.text.trim(),
          'objectives': _toList(_objectivesController.text),
          'requirements': _toList(_requirementsController.text),
          'resources': _toList(_resourcesController.text),
          'feasibility': _toList(_feasibilityController.text),
          'risks': _toList(_risksController.text),
          'expected_outcomes': _toList(_outcomesController.text),
          'ml_features': _existingMlFeatures,
        },
      );
      final completeness = await ProjectApi.getProjectCompleteness(
        widget.projectId,
      );

      if (!mounted) return;

      setState(() {
        _completeness = _toDouble(completeness['information_completeness']);
      });

      setState(() => _saving = false);

      await Navigator.push(
        context,
        MaterialPageRoute(
          builder: (_) =>
              AdaptiveQuestionnaireScreen(projectId: widget.projectId),
        ),
      );

      if (mounted) {
        await _loadProfile();
      }
    } catch (e) {
      if (!mounted) return;

      setState(() => _saving = false);
      _showMessage(e.toString(), error: true);
    }
  }

  Widget _sectionHeading(String title, String description) {
    return Padding(
      padding: const EdgeInsets.only(top: 22, bottom: 12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            title,
            style: const TextStyle(
              color: navy,
              fontSize: 17,
              fontWeight: FontWeight.bold,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            description,
            style: TextStyle(color: Colors.grey.shade600, fontSize: 12),
          ),
        ],
      ),
    );
  }

  Widget _textField({
    required TextEditingController controller,
    required String label,
    required String hint,
    int lines = 1,
    bool required = false,
  }) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 13),
      child: TextFormField(
        controller: controller,
        maxLines: lines,
        textCapitalization: TextCapitalization.sentences,
        decoration: InputDecoration(
          labelText: label,
          hintText: hint,
          alignLabelWithHint: lines > 1,
          filled: true,
          fillColor: Colors.white,
          border: OutlineInputBorder(borderRadius: BorderRadius.circular(10)),
        ),
        validator: required
            ? (value) {
                if (value == null || value.trim().isEmpty) {
                  return 'Please enter $label';
                }
                return null;
              }
            : null,
      ),
    );
  }

  Widget _buildCompleteness() {
    final progress = (_completeness / 100).clamp(0.0, 1.0);

    return Card(
      elevation: 1,
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                const Expanded(
                  child: Text(
                    'Information Completeness',
                    style: TextStyle(fontWeight: FontWeight.bold, color: navy),
                  ),
                ),
                Text(
                  '${_completeness.toStringAsFixed(1)}%',
                  style: const TextStyle(
                    fontWeight: FontWeight.bold,
                    color: navy,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),
            LinearProgressIndicator(
              value: progress,
              minHeight: 9,
              backgroundColor: Colors.grey.shade200,
              color: Colors.green,
            ),
            const SizedBox(height: 8),
            Text(
              'Complete the project information to improve project understanding.',
              style: TextStyle(fontSize: 12, color: Colors.grey.shade600),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildStepContent() {
    switch (_currentStep) {
      case 0:
        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            _sectionHeading(
              'Question 1 of 8 · Project idea',
              'In a few sentences, what are you planning to build?',
            ),
            _textField(
              controller: _ideaController,
              label: 'Project Idea',
              hint: 'Explain your project idea.',
              lines: 4,
              required: true,
            ),
          ],
        );
      case 1:
        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            _sectionHeading(
              'Question 2 of 8 · Project domain',
              'Which field will your project be used in?',
            ),
            _textField(
              controller: _domainController,
              label: 'Project Domain',
              hint: 'Example: Education, Healthcare, Finance',
              required: true,
            ),
          ],
        );
      case 2:
        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            _sectionHeading(
              'Question 3 of 8 · Project type',
              'What are you building: an app, website, hardware system, research project, etc.?',
            ),
            _textField(
              controller: _typeController,
              label: 'Project Type',
              hint: 'Example: Software, Mobile, Data, Cloud',
              required: true,
            ),
          ],
        );
      case 3:
        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            _sectionHeading(
              'Question 4 of 8 · Main objectives',
              'What should your project achieve?',
            ),
            _textField(
              controller: _objectivesController,
              label: 'Project Objectives',
              hint: 'Enter each objective on a separate line.',
              lines: 4,
            ),
          ],
        );
      case 4:
        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            _sectionHeading(
              'Question 5 of 8 · Requirements',
              'What important features or functions should it include?',
            ),
            _textField(
              controller: _requirementsController,
              label: 'Project Requirements',
              hint: 'Enter functional and non-functional requirements.',
              lines: 4,
            ),
          ],
        );
      case 5:
        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            _sectionHeading(
              'Question 6 of 8 · Resources',
              'What people, tools, software, equipment or budget will you need?',
            ),
            _textField(
              controller: _resourcesController,
              label: 'Required Resources',
              hint: 'Example: Team members, software, hardware, budget.',
              lines: 3,
            ),
          ],
        );
      case 6:
        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            _sectionHeading(
              'Question 7 of 8 · Feasibility',
              'Can your team complete this project with the time and resources available?',
            ),
            _textField(
              controller: _feasibilityController,
              label: 'Project Feasibility',
              hint: 'Explain technical, financial and operational feasibility.',
              lines: 4,
            ),
          ],
        );
      default:
        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            _sectionHeading(
              'Question 8 of 8 · Risks and expected results',
              'What problems might occur, and what result do you expect at the end?',
            ),
            _textField(
              controller: _risksController,
              label: 'Potential Project Risks',
              hint: 'Enter possible risks, one per line.',
              lines: 4,
            ),
            _textField(
              controller: _outcomesController,
              label: 'Expected Outcomes',
              hint: 'Describe the final results and deliverables.',
              lines: 4,
            ),
          ],
        );
    }
  }

  Widget _buildForm() {
    final isLastStep = _currentStep == 7;

    return Form(
      key: _formKey,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _buildCompleteness(),
          const SizedBox(height: 20),
          Row(
            children: List.generate(8, (index) {
              return Expanded(
                child: Container(
                  height: 6,
                  margin: EdgeInsets.only(right: index == 7 ? 0 : 5),
                  decoration: BoxDecoration(
                    color: index <= _currentStep ? navy : Colors.grey.shade300,
                    borderRadius: BorderRadius.circular(8),
                  ),
                ),
              );
            }),
          ),
          const SizedBox(height: 12),
          Text(
            'STEP ${_currentStep + 1} OF 8',
            style: const TextStyle(
              color: navy,
              fontSize: 12,
              fontWeight: FontWeight.bold,
              letterSpacing: 1,
            ),
          ),
          _buildStepContent(),
          const SizedBox(height: 24),
          Row(
            children: [
              if (_currentStep > 0)
                Expanded(
                  child: OutlinedButton.icon(
                    onPressed: _saving
                        ? null
                        : () => setState(() => _currentStep--),
                    icon: const Icon(Icons.arrow_back),
                    label: const Text('Back'),
                    style: OutlinedButton.styleFrom(
                      foregroundColor: navy,
                      padding: const EdgeInsets.symmetric(vertical: 14),
                    ),
                  ),
                ),
              if (_currentStep > 0) const SizedBox(width: 12),
              Expanded(
                child: ElevatedButton.icon(
                  onPressed: _saving
                      ? null
                      : () {
                          if (!_formKey.currentState!.validate()) return;
                          if (!isLastStep) {
                            setState(() => _currentStep++);
                          } else {
                            _openAdaptiveQuestionnaire();
                          }
                        },
                  icon: Icon(
                    isLastStep ? Icons.quiz_outlined : Icons.arrow_forward,
                  ),
                  label: Text(
                    isLastStep ? 'Continue to Questions' : 'Next',
                  ),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: navy,
                    foregroundColor: Colors.white,
                    padding: const EdgeInsets.symmetric(vertical: 14),
                  ),
                ),
              ),
            ],
          ),
          if (isLastStep) ...[
            const SizedBox(height: 12),
            SizedBox(
              width: double.infinity,
              height: 50,
              child: OutlinedButton.icon(
                onPressed: _saving ? null : _saveProfile,
                icon: const Icon(Icons.save_outlined),
                label: const Text('Save Project Profile'),
                style: OutlinedButton.styleFrom(
                  foregroundColor: navy,
                  side: const BorderSide(color: navy),
                ),
              ),
            ),
          ],
          const SizedBox(height: 30),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: background,
      appBar: AppBar(
        backgroundColor: navy,
        foregroundColor: Colors.white,
        title: const Text(
          'Project Profile',
          style: TextStyle(fontWeight: FontWeight.bold),
        ),
        actions: [
          IconButton(
            onPressed: _loading ? null : _loadProfile,
            tooltip: 'Refresh',
            icon: const Icon(Icons.refresh),
          ),
        ],
      ),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : _error != null
          ? Center(
              child: Padding(
                padding: const EdgeInsets.all(24),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const Icon(Icons.cloud_off, color: Colors.red, size: 42),
                    const SizedBox(height: 12),
                    const Text(
                      'Unable to load project profile',
                      style: TextStyle(fontWeight: FontWeight.bold),
                    ),
                    const SizedBox(height: 8),
                    Text(_error!, textAlign: TextAlign.center),
                    const SizedBox(height: 14),
                    ElevatedButton(
                      onPressed: _loadProfile,
                      child: const Text('Try Again'),
                    ),
                  ],
                ),
              ),
            )
          : RefreshIndicator(
              onRefresh: _loadProfile,
              child: ListView(
                padding: const EdgeInsets.all(16),
                children: [_buildForm()],
              ),
            ),
    );
  }
}
