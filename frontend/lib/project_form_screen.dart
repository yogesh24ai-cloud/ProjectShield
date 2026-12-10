import 'package:material_ui/material_ui.dart';

import 'project_api.dart';

class ProjectFormScreen extends StatefulWidget {
  final int? projectId;

  const ProjectFormScreen({super.key, this.projectId});

  @override
  State<ProjectFormScreen> createState() => _ProjectFormScreenState();
}

class _ProjectFormScreenState extends State<ProjectFormScreen> {
  final _formKey = GlobalKey<FormState>();
  final ScrollController _scrollController = ScrollController();

  int _currentStep = 0;
  bool _isLoading = false;
  bool _loadingProfile = false;
  int? _legacyIntegration;
  Map<String, dynamic>? _result;
  String? _error;
  String? _historyError;
  Map<String, dynamic> _savedProfile = {};
  List<dynamic> _analysisHistory = [];

  final Map<String, dynamic> _data = {};

  final Map<String, TextEditingController> _controllers = {};

  final List<Map<String, dynamic>> _steps = [
    {
      'title': 'Project basics',
      'subtitle': 'Tell us what you are planning to build.',
    },
    {
      'title': 'Team and planning',
      'subtitle': 'Enter details about your team and project plan.',
    },
    {
      'title': 'Project health',
      'subtitle': 'Tell us about project risks and readiness.',
    },
  ];

  final List<Map<String, dynamic>> _fields = [
    {
      'key': 'team_size',
      'label': 'Team size',
      'help': 'How many people will work on this project?',
      'hint': 'Example: 5',
      'step': 1,
      'number': true,
      'integer': true,
      'min': 1,
    },
    {
      'key': 'planned_budget_uah',
      'label': 'Planned project budget (UAH)',
      'help': 'What is the estimated total project budget?',
      'hint': 'Enter the budget amount',
      'step': 1,
      'number': true,
      'min': 0,
    },
    {
      'key': 'planned_effort_hours',
      'label': 'Estimated work hours',
      'help': 'How many total working hours do you expect?',
      'hint': 'Example: 500',
      'step': 1,
      'number': true,
      'min': 0,
    },
    {
      'key': 'dependency_count',
      'label': 'External dependencies',
      'help':
          'How many other systems or components does your project depend on?',
      'hint': 'Example: 2',
      'step': 1,
      'number': true,
      'integer': true,
      'min': 0,
    },
    {
      'key': 'vendor_count',
      'label': 'Number of external vendors',
      'help': 'How many outside companies or service providers are involved?',
      'hint': 'Example: 1',
      'step': 1,
      'number': true,
      'integer': true,
      'min': 0,
    },
    {
      'key': 'risk_register_count',
      'label': 'Identified project risks',
      'help': 'How many risks have you identified and documented?',
      'hint': 'Example: 5',
      'step': 1,
      'number': true,
      'integer': true,
      'min': 0,
    },
    {
      'key': 'planned_duration_months',
      'label': 'Planned duration (months)',
      'help': 'How many months do you expect the project to take?',
      'hint': 'Example: 6',
      'step': 1,
      'number': true,
      'min': 1,
    },
    {
      'key': 'team_avg_experience_years',
      'label': 'Average team experience (years)',
      'help': 'Approximately how many years of experience does each team member have on average?',
      'hint': 'Example: 2',
      'step': 2,
      'number': true,
      'min': 0,
    },
    {
      'key': 'resource_utilization_pct',
      'label': 'Team workload (%)',
      'help': 'How much of your team capacity is already being used?',
      'hint': 'Enter a percentage from 0 to 100',
      'step': 2,
      'number': true,
      'min': 0,
      'max': 100,
    },
    {
      'key': 'requirements_volatility_pct',
      'label': 'Expected requirement changes (%)',
      'help': 'How much do you expect project requirements to change?',
      'hint': 'Enter a percentage from 0 to 100',
      'step': 2,
      'number': true,
      'min': 0,
      'max': 100,
    },
    {
      'key': 'expected_team_turnover_pct',
      'label': 'Expected team changes (%)',
      'help': 'What percentage of your team might leave or be replaced?',
      'hint': 'Enter a percentage from 0 to 100',
      'step': 2,
      'number': true,
      'min': 0,
      'max': 100,
    },
    {
      'key': 'risk_mitigation_maturity_1_5',
      'label': 'Risk preparation (1–5)',
      'help': 'Rate your preparation: 1 = not prepared, 5 = very well prepared.',
      'hint': 'Enter a rating from 1 to 5',
      'step': 2,
      'number': true,
      'integer': true,
      'min': 1,
      'max': 5,
    },
    {
      'key': 'stakeholder_engagement_1_5',
      'label': 'Stakeholder involvement (1–5)',
      'help': 'Rate their involvement: 1 = rarely involved, 5 = actively involved.',
      'hint': 'Enter a rating from 1 to 5',
      'step': 2,
      'number': true,
      'integer': true,
      'min': 1,
      'max': 5,
    },
    {
      'key': 'expected_change_requests',
      'label': 'Expected change requests',
      'help': 'How many changes do you expect after the project begins?',
      'hint': 'Example: 3',
      'step': 2,
      'number': true,
      'integer': true,
      'min': 0,
    },
    {
      'key': 'data_quality_maturity_1_5',
      'label': 'Data readiness (1–5)',
      'help': 'Rate data quality: 1 = unreliable or disorganized, 5 = reliable and well organized.',
      'hint': 'Enter a rating from 1 to 5',
      'step': 2,
      'number': true,
      'integer': true,
      'min': 1,
      'max': 5,
    },
    {
      'key': 'security_requirements_level_1_5',
      'label': 'Security requirements (1–5)',
      'help': 'Rate security needs: 1 = basic protection, 5 = very strict protection.',
      'hint': 'Enter a rating from 1 to 5',
      'step': 2,
      'number': true,
      'integer': true,
      'min': 1,
      'max': 5,
    },
    {
      'key': 'governance_maturity_1_5',
      'label': 'Project management readiness (1–5)',
      'help':
          'Rate project organization: 1 = no clear process, 5 = clear and well-managed processes.',
      'hint': 'Enter a rating from 1 to 5',
      'step': 2,
      'number': true,
      'integer': true,
      'min': 1,
      'max': 5,
    },
  ];

  final Map<String, List<String>> _dropdownOptions = {
    'project_type': [
      'ERP',
      'cloud',
      'cybersecurity',
      'data',
      'infrastructure',
      'mobile',
      'software',
    ],
    'industry': [
      'education',
      'energy',
      'finance',
      'healthcare',
      'manufacturing',
      'public',
      'retail',
      'telecom',
    ],
    'methodology': ['Agile', 'Hybrid', 'Waterfall'],
    'complexity': ['low', 'medium', 'high', 'very_high'],
    'priority': ['low', 'medium', 'high', 'critical'],
  };

  final Map<String, String> _dropdownLabels = {
    'project_type': 'What type of project are you building?',
    'industry': 'Which area does your project belong to?',
    'methodology': 'How will you manage the project?',
    'complexity': 'How difficult is your project?',
    'priority': 'How important or urgent is your project?',
  };

  final Map<String, String> _dropdownHelp = {
    'project_type':
        'Example: A mobile app, website, cloud system, or data project.',
    'industry': 'Choose the field where your project will be used.',
    'methodology': 'Agile means working in smaller stages. Waterfall follows a fixed sequence. Hybrid combines both.',
    'complexity': 'Consider the number of features, technical difficulty, and integrations.',
    'priority': 'Choose how urgent or important the project is.',
  };

  @override
  void initState() {
    super.initState();

    for (final field in _fields) {
      _controllers[field['key']] = TextEditingController();
    }

    if (widget.projectId != null) {
      _loadingProfile = true;
      _loadSavedProject();
    }
  }

  @override
  void dispose() {
    for (final controller in _controllers.values) {
      controller.dispose();
    }

    _scrollController.dispose();
    super.dispose();
  }

  List<String> get _allFeatureKeys => [
    ..._dropdownOptions.keys,
    ..._fields.map((field) => field['key'] as String),
    'legacy_integration_required',
  ];

  int get _completedFeatureCount {
    return _allFeatureKeys.where((key) {
      if (key == 'legacy_integration_required') {
        return _legacyIntegration != null;
      }

      if (_dropdownOptions.containsKey(key)) {
        return (_data[key]?.toString().trim().isNotEmpty ?? false);
      }

      return _controllers[key]?.text.trim().isNotEmpty ?? false;
    }).length;
  }

  Future<void> _loadSavedProject() async {
    final projectId = widget.projectId;
    if (projectId == null) return;

    try {
      final results = await Future.wait([
        ProjectApi.getProjectProfile(projectId),
        ProjectApi.getProjectRiskAnalyses(projectId),
      ]);

      if (!mounted) return;

      final profile = Map<String, dynamic>.from(results[0] as Map);
      final rawFeatures = profile['ml_features'];
      final features = rawFeatures is Map
          ? Map<String, dynamic>.from(rawFeatures)
          : <String, dynamic>{};

      _savedProfile = profile;
      _data
        ..clear()
        ..addAll({
          for (final key in _dropdownOptions.keys)
            if (features[key] is String &&
                _dropdownOptions[key]!.contains(features[key]))
              key: features[key],
        });

      for (final field in _fields) {
        final key = field['key'] as String;
        final value = features[key];
        if (value != null) {
          _controllers[key]!.text = value.toString();
        }
      }

      final rawLegacy = features['legacy_integration_required'];
      if (rawLegacy is bool) {
        _legacyIntegration = rawLegacy ? 1 : 0;
      } else {
        final legacy = int.tryParse(rawLegacy?.toString() ?? '');
        _legacyIntegration = legacy == 0 || legacy == 1 ? legacy : null;
      }

      setState(() {
        _analysisHistory = results[1] as List<dynamic>;
        _loadingProfile = false;
      });
    } catch (e) {
      if (!mounted) return;

      setState(() {
        _error = e.toString();
        _loadingProfile = false;
      });
    }
  }

  String _displayValue(String value) {
    return value
        .replaceAll('_', ' ')
        .split(' ')
        .map(
          (word) => word.isEmpty
              ? word
              : '${word[0].toUpperCase()}${word.substring(1)}',
        )
        .join(' ');
  }

  Widget _buildDropdown(String key) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            _dropdownLabels[key]!,
            style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w600),
          ),
          const SizedBox(height: 6),
          Text(
            _dropdownHelp[key]!,
            style: TextStyle(fontSize: 12, color: Colors.grey.shade600),
          ),
          const SizedBox(height: 10),
          DropdownButtonFormField<String>(
            initialValue: _data[key] as String?,
            isExpanded: true,
            decoration: const InputDecoration(
              border: OutlineInputBorder(),
              contentPadding: EdgeInsets.symmetric(
                horizontal: 12,
                vertical: 14,
              ),
            ),
            items: _dropdownOptions[key]!
                .map(
                  (value) => DropdownMenuItem(
                    value: value,
                    child: Text(_displayValue(value)),
                  ),
                )
                .toList(),
            validator: (value) =>
                value == null ? 'Please select ${_displayValue(key)}' : null,
            onChanged: (value) {
              if (value != null) {
                setState(() {
                  _data[key] = value;
                });
              }
            },
          ),
        ],
      ),
    );
  }

  Widget _buildNumberField(Map<String, dynamic> field) {
    final key = field['key'] as String;
    final controller = _controllers[key]!;

    return Padding(
      padding: const EdgeInsets.only(bottom: 20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            field['label'] as String,
            style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w600),
          ),
          const SizedBox(height: 6),
          Text(
            field['help'] as String,
            style: TextStyle(fontSize: 12, color: Colors.grey.shade600),
          ),
          const SizedBox(height: 10),
          TextFormField(
            controller: controller,
            keyboardType: const TextInputType.numberWithOptions(decimal: true),
            decoration: InputDecoration(
              hintText: field['hint'] as String,
              border: const OutlineInputBorder(),
              contentPadding: const EdgeInsets.symmetric(
                horizontal: 12,
                vertical: 14,
              ),
            ),
            validator: (value) {
              if (value == null || value.trim().isEmpty) {
                return 'Please enter ${field['label']}';
              }

              final number = double.tryParse(value.trim());

              if (number == null || !number.isFinite) {
                return 'Enter a valid number';
              }

              if (number < (field['min'] as num)) {
                return 'Minimum value is ${field['min']}';
              }

              if (field['max'] != null && number > (field['max'] as num)) {
                return 'Maximum value is ${field['max']}';
              }

              if (field['integer'] == true &&
                  number != number.roundToDouble()) {
                return 'Enter a whole number';
              }

              return null;
            },
            onChanged: (_) => setState(() {}),
          ),
        ],
      ),
    );
  }

  Widget _buildStepContent(int step) {
    if (step == 0) {
      return Column(
        children: _dropdownOptions.keys
            .map((key) => _buildDropdown(key))
            .toList(),
      );
    }

    return Column(
      children:
          _fields
              .where((field) => field['step'] == step)
              .map(_buildNumberField)
              .toList()
            ..addAll(
              step == 2
                  ? [
                      DropdownButtonFormField<int>(
                        initialValue: _legacyIntegration,
                        decoration: const InputDecoration(
                          labelText: 'Legacy system integration required',
                          helperText: 'Choose whether an existing system must be integrated.',
                          border: OutlineInputBorder(),
                        ),
                        items: const [
                          DropdownMenuItem(value: 0, child: Text('No')),
                          DropdownMenuItem(value: 1, child: Text('Yes')),
                        ],
                        validator: (value) => value == null
                            ? 'Select whether legacy integration is required'
                            : null,
                        onChanged: (value) {
                          setState(() => _legacyIntegration = value);
                        },
                      ),
                    ]
                  : [],
            ),
    );
  }

  void _goToStep(int step) {
    setState(() {
      _currentStep = step;
      _error = null;
    });
  }

  void _saveCurrentStep() {
    for (final field in _fields.where(
      (field) => field['step'] == _currentStep,
    )) {
      final key = field['key'] as String;
      final value = _controllers[key]!.text.trim();
      final number = double.parse(value);

      _data[key] = field['integer'] == true ? number.toInt() : number;
    }

    if (_currentStep == 2 && _legacyIntegration != null) {
      _data['legacy_integration_required'] = _legacyIntegration;
    }
  }

  Widget _buildMlCompletenessCard() {
    final progress = _completedFeatureCount / _allFeatureKeys.length;

    return Card(
      color: const Color(0xFFEAF0F7),
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                const Icon(Icons.data_usage_outlined, color: Color(0xFF14243A)),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    'ML risk inputs: $_completedFeatureCount/'
                    '${_allFeatureKeys.length}',
                    style: const TextStyle(
                      color: Color(0xFF14243A),
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ),
                if (widget.projectId != null)
                  Text(
                    '${_analysisHistory.length} previous',
                    style: TextStyle(color: Colors.grey.shade700),
                  ),
              ],
            ),
            const SizedBox(height: 8),
            LinearProgressIndicator(
              value: progress,
              minHeight: 7,
              backgroundColor: Colors.white,
              color: const Color(0xFF2878D0),
            ),
            const SizedBox(height: 7),
            Text(
              'These 23 saved model inputs are separate from profile and '
              'questionnaire completeness. Enter only known planning values.',
              style: TextStyle(color: Colors.grey.shade800, fontSize: 12),
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _submitPrediction() async {
    if (!_formKey.currentState!.validate()) {
      return;
    }

    _saveCurrentStep();

    if (_legacyIntegration == null ||
        _completedFeatureCount != _allFeatureKeys.length) {
      setState(() {
        _error =
            'Complete all ${_allFeatureKeys.length} ML inputs before analysis.';
      });
      return;
    }

    _data['legacy_integration_required'] = _legacyIntegration;

    setState(() {
      _isLoading = true;
      _error = null;
      _result = null;
    });

    try {
      final Map<String, dynamic> result;
      if (widget.projectId == null) {
        result = await ProjectApi.predictProjectRisk(
          Map<String, dynamic>.from(_data),
        );
      } else {
        final profile = Map<String, dynamic>.from(_savedProfile)
          ..['ml_features'] = Map<String, dynamic>.from(_data);
        await ProjectApi.saveProjectProfile(
          projectId: widget.projectId!,
          profile: profile,
        );
        result = await ProjectApi.analyzeSavedProject(widget.projectId!);
      }

      if (!mounted) return;

      setState(() {
        _result = result;
        _isLoading = false;
      });

      if (widget.projectId != null) {
        try {
          final history = await ProjectApi.getProjectRiskAnalyses(
            widget.projectId!,
          );
          if (!mounted) return;
          setState(() {
            _analysisHistory = history;
            _historyError = null;
          });
        } catch (e) {
          if (!mounted) return;
          setState(() => _historyError = e.toString());
        }
      }
    } catch (e) {
      if (!mounted) return;

      setState(() {
        _error = e.toString();
        _isLoading = false;
      });
    }
  }

  Color _riskColor(String risk) {
    switch (risk.toLowerCase()) {
      case 'high':
        return Colors.red;
      case 'medium':
        return Colors.orange;
      case 'low':
        return Colors.green;
      default:
        return Colors.blue;
    }
  }

  Widget _buildResult() {
    if (_result == null) return const SizedBox.shrink();

    final risk = _result!['predicted_risk']?.toString() ?? 'Unknown';

    final probabilities =
        _result!['probabilities'] as Map<String, dynamic>? ?? {};

    final explanations = _result!['explanations'];

    return Card(
      margin: const EdgeInsets.only(top: 24),
      elevation: 2,
      child: Padding(
        padding: const EdgeInsets.all(18),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(
              'Project risk prediction',
              style: TextStyle(fontSize: 20, fontWeight: FontWeight.bold),
            ),
            const SizedBox(height: 16),
            Center(
              child: Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 28,
                  vertical: 16,
                ),
                decoration: BoxDecoration(
                  color: _riskColor(risk).withValues(alpha: 0.12),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Column(
                  children: [
                    Text(
                      risk.toUpperCase(),
                      style: TextStyle(
                        fontSize: 28,
                        fontWeight: FontWeight.bold,
                        color: _riskColor(risk),
                      ),
                    ),
                    const Text('Predicted project risk'),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 20),
            const Text(
              'Risk probability distribution',
              style: TextStyle(fontWeight: FontWeight.bold),
            ),
            const SizedBox(height: 10),
            ...probabilities.entries.map((entry) {
              final rawValue = entry.value;
              final value = rawValue is num
                  ? rawValue.toDouble()
                  : double.tryParse(rawValue.toString()) ?? 0;

              return Padding(
                padding: const EdgeInsets.only(bottom: 12),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Text(_displayValue(entry.key)),
                        Text('$value%'),
                      ],
                    ),
                    const SizedBox(height: 5),
                    LinearProgressIndicator(
                      value: (value / 100).clamp(0.0, 1.0),
                      minHeight: 8,
                      borderRadius: BorderRadius.circular(10),
                      color: _riskColor(entry.key),
                    ),
                  ],
                ),
              );
            }),
            if (explanations != null) ...[
              const Divider(height: 28),
              const Text(
                'Risk indicators and recommendations',
                style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
              ),
              const SizedBox(height: 6),
              Text(
                'These factors come from ProjectShield’s configured '
                'planning rules; they are not feature-attribution '
                'explanations from the ML model.',
                style: TextStyle(color: Colors.grey.shade700, fontSize: 12),
              ),
              const SizedBox(height: 10),
              if (explanations is List)
                ...explanations.map((item) {
                  if (item is Map) {
                    return Padding(
                      padding: const EdgeInsets.only(bottom: 14),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            item['factor']?.toString() ?? '',
                            style: const TextStyle(fontWeight: FontWeight.bold),
                          ),
                          if (item['issue'] != null)
                            Text(item['issue'].toString()),
                          if (item['recommendation'] != null)
                            Text(
                              'Recommendation: ${item['recommendation']}',
                              style: const TextStyle(color: Colors.green),
                            ),
                        ],
                      ),
                    );
                  }

                  return Text(item.toString());
                })
              else
                Text(explanations.toString()),
            ],

            // RETURN TO LIVE DASHBOARD
            const SizedBox(height: 15),
            SizedBox(
              width: double.infinity,
              child: ElevatedButton.icon(
                onPressed: () {
                  if (widget.projectId != null) {
                    Navigator.pop(context);
                  } else {
                    Navigator.pop(context, {
                      'result': _result,
                      'project_data': Map<String, dynamic>.from(_data),
                    });
                  }
                },
                icon: const Icon(Icons.dashboard_outlined),
                label: Text(
                  widget.projectId == null
                      ? 'Return to Live Dashboard'
                      : 'Return to Project Workspace',
                ),
                style: ElevatedButton.styleFrom(
                  backgroundColor: const Color(0xFF14243A),
                  foregroundColor: Colors.white,
                  padding: const EdgeInsets.symmetric(vertical: 15),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  void _viewHistoricalResult(Map<String, dynamic> result) {
    setState(() {
      _result = result;
    });

    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted || !_scrollController.hasClients) return;
      _scrollController.animateTo(
        0,
        duration: const Duration(milliseconds: 350),
        curve: Curves.easeInOut,
      );
    });
  }

  Widget _buildHistoryCard() {
    if (widget.projectId == null) return const SizedBox.shrink();

    return Card(
      margin: const EdgeInsets.only(top: 18),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(
              'Previous Risk Analyses',
              style: TextStyle(
                color: Color(0xFF14243A),
                fontSize: 17,
                fontWeight: FontWeight.bold,
              ),
            ),
            const SizedBox(height: 8),
            if (_historyError != null)
              Text(
                'Unable to load previous analyses: $_historyError',
                style: const TextStyle(color: Colors.red),
              )
            else if (_analysisHistory.isEmpty)
              Text(
                'No saved analyses yet. Run an analysis to create the first record.',
                style: TextStyle(color: Colors.grey.shade700),
              )
            else
              ..._analysisHistory.map((entry) {
                final record = entry is Map
                    ? Map<String, dynamic>.from(entry)
                    : <String, dynamic>{};
                final rawResult = record['result'];
                final result = rawResult is Map
                    ? Map<String, dynamic>.from(rawResult)
                    : <String, dynamic>{};
                final risk = result['predicted_risk']?.toString() ?? 'Unknown';
                final createdAt =
                    record['created_at']?.toString() ?? 'Time unavailable';

                return ListTile(
                  contentPadding: EdgeInsets.zero,
                  leading: Icon(Icons.shield_outlined, color: _riskColor(risk)),
                  title: Text(
                    '${_displayValue(risk)} risk',
                    style: TextStyle(
                      color: _riskColor(risk),
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  subtitle: Text(createdAt),
                  trailing: const Icon(Icons.open_in_new),
                  onTap: () => _viewHistoricalResult(result),
                );
              }),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text(
          widget.projectId == null ? 'ProjectShield' : 'Project Risk Analysis',
        ),
        centerTitle: true,
      ),
      body: _loadingProfile
          ? const Center(child: CircularProgressIndicator())
          : SafeArea(
              child: Form(
                key: _formKey,
                child: SingleChildScrollView(
                  controller: _scrollController,
                  padding: const EdgeInsets.all(20),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text(
                        'Project Risk Assessment',
                        style: TextStyle(
                          fontSize: 23,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                      const SizedBox(height: 6),
                      Text(
                        widget.projectId == null
                            ? 'Enter all actual planning values to assess project risk.'
                            : 'Complete this project’s saved ML inputs to run its risk analysis.',
                        style: TextStyle(color: Colors.grey.shade600),
                      ),
                      const SizedBox(height: 22),
                      _buildMlCompletenessCard(),
                      const SizedBox(height: 18),

                      Row(
                        children: List.generate(3, (index) {
                          final active = index <= _currentStep;

                          return Expanded(
                            child: Container(
                              margin: const EdgeInsets.only(right: 5),
                              height: 6,
                              decoration: BoxDecoration(
                                color: active
                                    ? Theme.of(context).colorScheme.primary
                                    : Colors.grey.shade300,
                                borderRadius: BorderRadius.circular(10),
                              ),
                            ),
                          );
                        }),
                      ),
                      const SizedBox(height: 22),

                      Text(
                        'STEP ${_currentStep + 1} OF 3',
                        style: TextStyle(
                          color: Theme.of(context).colorScheme.primary,
                          fontWeight: FontWeight.bold,
                          fontSize: 12,
                        ),
                      ),
                      const SizedBox(height: 8),
                      Text(
                        _steps[_currentStep]['title'] as String,
                        style: const TextStyle(
                          fontSize: 21,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                      const SizedBox(height: 5),
                      Text(
                        _steps[_currentStep]['subtitle'] as String,
                        style: TextStyle(color: Colors.grey.shade600),
                      ),
                      const SizedBox(height: 24),

                      _buildStepContent(_currentStep),

                      if (_error != null) ...[
                        const SizedBox(height: 12),
                        Text(
                          _error!,
                          style: const TextStyle(color: Colors.red),
                        ),
                      ],

                      const SizedBox(height: 24),

                      Row(
                        children: [
                          if (_currentStep > 0)
                            Expanded(
                              child: OutlinedButton(
                                onPressed: _isLoading
                                    ? null
                                    : () => _goToStep(_currentStep - 1),
                                child: const Text('Back'),
                              ),
                            ),
                          if (_currentStep > 0) const SizedBox(width: 12),
                          Expanded(
                            child: ElevatedButton(
                              onPressed: _isLoading
                                  ? null
                                  : () {
                                      if (!_formKey.currentState!.validate()) {
                                        return;
                                      }

                                      if (_currentStep < 2) {
                                        _saveCurrentStep();
                                        _goToStep(_currentStep + 1);
                                      } else {
                                        _submitPrediction();
                                      }
                                    },
                              child: _isLoading
                                  ? const SizedBox(
                                      height: 20,
                                      width: 20,
                                      child: CircularProgressIndicator(
                                        strokeWidth: 2,
                                        color: Colors.white,
                                      ),
                                    )
                                  : Text(
                                      _currentStep == 2
                                          ? widget.projectId == null
                                                ? 'Predict project risk'
                                                : 'Save inputs and analyze'
                                          : 'Continue',
                                    ),
                            ),
                          ),
                        ],
                      ),

                      _buildResult(),
                      _buildHistoryCard(),
                    ],
                  ),
                ),
              ),
            ),
    );
  }
}
