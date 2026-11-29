
import 'package:flutter/material.dart';
import 'project_api.dart';

class ProjectFormScreen extends StatefulWidget {
  const ProjectFormScreen({super.key});

  @override
  State<ProjectFormScreen> createState() => _ProjectFormScreenState();
}

class _ProjectFormScreenState extends State<ProjectFormScreen> {
  final _formKey = GlobalKey<FormState>();
  final PageController _pageController = PageController();

  int _currentStep = 0;
  bool _isLoading = false;
  bool _legacyIntegration = false;
  Map<String, dynamic>? _result;
  String? _error;

  final Map<String, dynamic> _data = {
    'project_type': 'software',
    'industry': 'education',
    'methodology': 'Waterfall',
    'complexity': 'medium',
    'priority': 'medium',
  };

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
      'help': 'How many other systems or components does your project depend on?',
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
      'help': 'How well prepared are you to prevent or handle project risks?',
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
      'help': 'How actively do teachers, clients, or project supervisors participate?',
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
      'help': 'How reliable and organized is the data your project will use?',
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
      'help': 'How demanding are the security requirements for your project?',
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
      'help': 'How well organized are the project rules, reviews, and approvals?',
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
    'industry':
        'Choose the field where your project will be used.',
    'methodology':
        'Agile means working in smaller stages. Waterfall follows a fixed sequence. Hybrid combines both.',
    'complexity':
        'Consider the number of features, technical difficulty, and integrations.',
    'priority':
        'Choose how urgent or important the project is.',
  };

  @override
  void initState() {
    super.initState();

    for (final field in _fields) {
      _controllers[field['key']] = TextEditingController();
    }
  }

  @override
  void dispose() {
    for (final controller in _controllers.values) {
      controller.dispose();
    }

    _pageController.dispose();
    super.dispose();
  }

  String _displayValue(String value) {
    return value
        .replaceAll('_', ' ')
        .split(' ')
        .map((word) => word.isEmpty
            ? word
            : '${word[0].toUpperCase()}${word.substring(1)}')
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
            style: const TextStyle(
              fontSize: 15,
              fontWeight: FontWeight.w600,
            ),
          ),
          const SizedBox(height: 6),
          Text(
            _dropdownHelp[key]!,
            style: TextStyle(
              fontSize: 12,
              color: Colors.grey.shade600,
            ),
          ),
          const SizedBox(height: 10),
          DropdownButtonFormField<String>(
            value: _data[key] as String,
            isExpanded: true,
            decoration: const InputDecoration(
              border: OutlineInputBorder(),
              contentPadding:
                  EdgeInsets.symmetric(horizontal: 12, vertical: 14),
            ),
            items: _dropdownOptions[key]!
                .map(
                  (value) => DropdownMenuItem(
                    value: value,
                    child: Text(_displayValue(value)),
                  ),
                )
                .toList(),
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
            style: const TextStyle(
              fontSize: 15,
              fontWeight: FontWeight.w600,
            ),
          ),
          const SizedBox(height: 6),
          Text(
            field['help'] as String,
            style: TextStyle(
              fontSize: 12,
              color: Colors.grey.shade600,
            ),
          ),
          const SizedBox(height: 10),
          TextFormField(
            controller: controller,
            keyboardType:
                const TextInputType.numberWithOptions(decimal: true),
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

              if (field['max'] != null &&
                  number > (field['max'] as num)) {
                return 'Maximum value is ${field['max']}';
              }

              if (field['integer'] == true &&
                  number != number.roundToDouble()) {
                return 'Enter a whole number';
              }

              return null;
            },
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
      children: _fields
          .where((field) => field['step'] == step)
          .map(_buildNumberField)
          .toList()
        ..addAll(
          step == 2
              ? [
                  SwitchListTile(
                    contentPadding: EdgeInsets.zero,
                    title: const Text(
                      'Does your project use an existing/older system?',
                      style: TextStyle(fontWeight: FontWeight.w600),
                    ),
                    subtitle: const Text(
                      'For example, connecting your project to an older college or company system.',
                    ),
                    value: _legacyIntegration,
                    onChanged: (value) {
                      setState(() {
                        _legacyIntegration = value;
                      });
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

    _pageController.animateToPage(
      step,
      duration: const Duration(milliseconds: 300),
      curve: Curves.easeInOut,
    );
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
  }

  Future<void> _submitPrediction() async {
    if (!_formKey.currentState!.validate()) {
      return;
    }

    _saveCurrentStep();

    _data['legacy_integration_required'] =
        _legacyIntegration ? 1 : 0;

    setState(() {
      _isLoading = true;
      _error = null;
      _result = null;
    });

    try {
      final result = await ProjectApi.predictProjectRisk(
        Map<String, dynamic>.from(_data),
      );

      if (!mounted) return;

      setState(() {
        _result = result;
        _isLoading = false;
      });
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

    final risk =
        _result!['predicted_risk']?.toString() ?? 'Unknown';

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
              style: TextStyle(
                fontSize: 20,
                fontWeight: FontWeight.bold,
              ),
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
              'Risk probability',
              style: TextStyle(fontWeight: FontWeight.bold),
            ),
            const SizedBox(height: 10),
            ...probabilities.entries.map((entry) {
              final value = (entry.value as num).toDouble();

              return Padding(
                padding: const EdgeInsets.only(bottom: 12),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      mainAxisAlignment:
                          MainAxisAlignment.spaceBetween,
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
                'Risk explanation and recommendations',
                style: TextStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.bold,
                ),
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
                            style: const TextStyle(
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                          if (item['issue'] != null)
                            Text(item['issue'].toString()),
                          if (item['recommendation'] != null)
                            Text(
                              'Recommendation: ${item['recommendation']}',
                              style: const TextStyle(
                                color: Colors.green,
                              ),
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
                  Navigator.pop(
                    context,
                    {
                      'result': _result,
                      'project_data':
                          Map<String, dynamic>.from(_data),
                    },
                  );
                },
                icon: const Icon(Icons.dashboard_outlined),
                label: const Text('Return to Live Dashboard'),
                style: ElevatedButton.styleFrom(
                  backgroundColor: const Color(0xFF14243A),
                  foregroundColor: Colors.white,
                  padding:
                      const EdgeInsets.symmetric(vertical: 15),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('ProjectShield'),
        centerTitle: true,
      ),
      body: SafeArea(
        child: Form(
          key: _formKey,
          child: SingleChildScrollView(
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
                  'Answer a few simple questions to understand your project risk.',
                  style: TextStyle(color: Colors.grey.shade600),
                ),
                const SizedBox(height: 22),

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
                    if (_currentStep > 0)
                      const SizedBox(width: 12),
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
                                    ? 'Predict project risk'
                                    : 'Continue',
                              ),
                      ),
                    ),
                  ],
                ),

                _buildResult(),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
