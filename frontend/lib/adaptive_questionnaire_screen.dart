import 'package:material_ui/material_ui.dart';

import 'project_api.dart';
import 'project_form_screen.dart';

class AdaptiveQuestionnaireScreen extends StatefulWidget {
  final int projectId;

  const AdaptiveQuestionnaireScreen({super.key, required this.projectId});

  @override
  State<AdaptiveQuestionnaireScreen> createState() =>
      _AdaptiveQuestionnaireScreenState();
}

class _AdaptiveQuestionnaireScreenState
    extends State<AdaptiveQuestionnaireScreen> {
  static const Color navy = Color(0xFF14243A);
  static const Color background = Color(0xFFF5F6F3);
  static const Color blue = Color(0xFF2878D0);

  bool _loading = true;
  bool _saving = false;
  int _currentQuestionIndex = 0;

  String? _error;
  String _domain = 'Detecting project domain...';

  double _completeness = 0;
  double _questionnaireCompleteness = 0;
  double _mlFeatureCompleteness = 0;
  int _completedMlFeatures = 0;
  int _totalMlFeatures = 23;

  List<dynamic> _questions = [];
  List<dynamic> _missingItems = [];
  List<dynamic> _missingRequiredQuestions = [];
  List<dynamic> _missingMlFeatures = [];

  final Map<String, TextEditingController> _controllers = {};

  Map<String, dynamic> _asMap(dynamic value) {
    if (value is Map) {
      return Map<String, dynamic>.from(value);
    }
    return {};
  }

  Map<String, dynamic> _responseData(Map<String, dynamic> response) {
    final data = response['data'];

    if (data is Map) {
      return Map<String, dynamic>.from(data);
    }

    return response;
  }

  double _readCompleteness(Map<String, dynamic> response) {
    final data = _responseData(response);

    final value =
        data['completeness'] ??
        data['completeness_percentage'] ??
        data['information_completeness'] ??
        data['percentage'] ??
        data['completion_percentage'];

    if (value is num) return value.toDouble();

    return double.tryParse(value?.toString() ?? '') ?? 0;
  }

  double _readPercent(dynamic value) {
    if (value is num) return value.toDouble();
    return double.tryParse(value?.toString() ?? '') ?? 0;
  }

  void _disposeControllers() {
    for (final controller in _controllers.values) {
      controller.dispose();
    }
    _controllers.clear();
  }

  @override
  void initState() {
    super.initState();
    _loadData();
  }

  @override
  void dispose() {
    _disposeControllers();
    super.dispose();
  }

  Future<void> _loadData() async {
    if (!mounted) return;

    setState(() {
      _loading = true;
      _error = null;
    });

    try {
      final results = await Future.wait([
        ProjectApi.getAdaptiveQuestionnaire(widget.projectId),
        ProjectApi.getProjectCompleteness(widget.projectId),
      ]);

      if (!mounted) return;

      final questionnaire = _responseData(_asMap(results[0]));
      final completenessResponse = _asMap(results[1]);
      final completenessData = _responseData(completenessResponse);

      final questionsValue = questionnaire['questions'];
      final answers = _asMap(questionnaire['answers']);

      final questions = questionsValue is List ? questionsValue : <dynamic>[];

      _disposeControllers();

      for (final item in questions) {
        final question = _asMap(item);
        final id = (question['id'] ?? '').toString();

        if (id.isEmpty) continue;

        final answer = answers[id];

        _controllers[id] = TextEditingController(
          text: answer?.toString() ?? '',
        );
      }

      final missing =
          completenessData['missing_items'] ??
          completenessData['missing'] ??
          completenessData['incomplete_items'];
      final missingQuestions = completenessData['missing_required_questions'];
      final missingMlFeatures = completenessData['missing_ml_features'];

      setState(() {
        _questions = questions;
        _domain =
            (questionnaire['domain'] ??
                    questionnaire['detected_domain'] ??
                    'General Software')
                .toString();

        _completeness = _readCompleteness(completenessResponse);
        _questionnaireCompleteness = _readPercent(
          completenessData['questionnaire_completeness'],
        );
        _mlFeatureCompleteness = _readPercent(
          completenessData['ml_feature_completeness'],
        );
        _completedMlFeatures =
            int.tryParse(
              completenessData['completed_ml_features']?.toString() ?? '',
            ) ??
            0;
        _totalMlFeatures =
            int.tryParse(
              completenessData['total_ml_features']?.toString() ?? '',
            ) ??
            23;

        _missingItems = missing is List ? missing : [];
        _missingRequiredQuestions = missingQuestions is List
            ? missingQuestions
            : [];
        _missingMlFeatures = missingMlFeatures is List ? missingMlFeatures : [];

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

  Future<void> _saveAnswers() async {
    if (_saving) return;

    final answers = <String, dynamic>{};

    for (final question in _questions) {
      final item = _asMap(question);
      final id = (item['id'] ?? '').toString();

      if (id.isEmpty) continue;

      final controller = _controllers[id];
      final answer = controller?.text.trim() ?? '';

      if (item['required'] == true && answer.isEmpty) {
        _message('Please answer: ${item['text'] ?? id}', error: true);
        return;
      }

      if (answer.isNotEmpty) {
        answers[id] = answer;
      }
    }

    setState(() => _saving = true);

    try {
      await ProjectApi.saveAdaptiveQuestionnaire(
        projectId: widget.projectId,
        answers: answers,
      );

      if (!mounted) return;

      _message('Questionnaire answers saved successfully.');

      await _loadData();
    } catch (e) {
      if (!mounted) return;
      _message(e.toString(), error: true);
    } finally {
      if (mounted) {
        setState(() => _saving = false);
      }
    }
  }

  Future<void> _openRiskAnalysis() async {
    await Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => ProjectFormScreen(projectId: widget.projectId),
      ),
    );

    if (!mounted) return;
    await _loadData();
  }

  void _message(String message, {bool error = false}) {
    if (!mounted) return;

    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(message),
        backgroundColor: error ? Colors.red : Colors.green,
      ),
    );
  }

  Widget _buildCompletenessCard() {
    final progress = (_completeness / 100).clamp(0.0, 1.0).toDouble();
    final questionnaireProgress = (_questionnaireCompleteness / 100)
        .clamp(0.0, 1.0)
        .toDouble();
    final mlProgress = (_mlFeatureCompleteness / 100)
        .clamp(0.0, 1.0)
        .toDouble();

    return Card(
      elevation: 1,
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Row(
              children: [
                Icon(Icons.checklist_outlined, color: navy),
                SizedBox(width: 9),
                Expanded(
                  child: Text(
                    'Project Information Completeness',
                    style: TextStyle(
                      color: navy,
                      fontWeight: FontWeight.bold,
                      fontSize: 16,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 14),
            Text(
              '${_completeness.toStringAsFixed(1)}%',
              style: const TextStyle(
                color: navy,
                fontSize: 25,
                fontWeight: FontWeight.bold,
              ),
            ),
            const SizedBox(height: 9),
            LinearProgressIndicator(
              value: progress,
              minHeight: 9,
              backgroundColor: Colors.grey.shade200,
              color: Colors.green,
            ),
            const SizedBox(height: 15),
            _buildCompletenessMetric(
              label: 'Required questionnaire answers',
              detail:
                  '${_questionnaireCompleteness.toStringAsFixed(1)}% complete',
              progress: questionnaireProgress,
              color: blue,
            ),
            const SizedBox(height: 13),
            _buildCompletenessMetric(
              label: 'ML risk-analysis inputs (separate)',
              detail:
                  '$_completedMlFeatures/$_totalMlFeatures collected · '
                  '${_mlFeatureCompleteness.toStringAsFixed(1)}%',
              progress: mlProgress,
              color: Colors.orange,
            ),
            if (_missingItems.isNotEmpty) ...[
              const SizedBox(height: 14),
              const Text(
                'Information still required:',
                style: TextStyle(fontWeight: FontWeight.bold),
              ),
              const SizedBox(height: 6),
              ..._missingItems.map(
                (item) => Padding(
                  padding: const EdgeInsets.symmetric(vertical: 3),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Icon(
                        Icons.info_outline,
                        color: Colors.orange,
                        size: 17,
                      ),
                      const SizedBox(width: 7),
                      Expanded(child: Text(item.toString())),
                    ],
                  ),
                ),
              ),
            ],
            if (_missingRequiredQuestions.isNotEmpty) ...[
              const SizedBox(height: 12),
              const Text(
                'Required questionnaire answers still needed:',
                style: TextStyle(fontWeight: FontWeight.w600),
              ),
              const SizedBox(height: 5),
              ..._missingRequiredQuestions.map(
                (question) => Padding(
                  padding: const EdgeInsets.symmetric(vertical: 2),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text('- '),
                      Expanded(child: Text(question.toString())),
                    ],
                  ),
                ),
              ),
            ],
            if (_missingMlFeatures.isNotEmpty) ...[
              const SizedBox(height: 8),
              Text(
                'Complete the ML inputs in Risk Analysis to run a prediction.',
                style: TextStyle(color: Colors.grey.shade700),
              ),
            ],
          ],
        ),
      ),
    );
  }

  Widget _buildCompletenessMetric({
    required String label,
    required String detail,
    required double progress,
    required Color color,
  }) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Expanded(
              child: Text(
                label,
                style: const TextStyle(
                  color: navy,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
            Text(
              detail,
              style: TextStyle(color: Colors.grey.shade700, fontSize: 12),
            ),
          ],
        ),
        const SizedBox(height: 6),
        LinearProgressIndicator(
          value: progress,
          minHeight: 6,
          backgroundColor: Colors.grey.shade200,
          color: color,
        ),
      ],
    );
  }

  Widget _buildQuestionCard(dynamic item, int index) {
    final question = _asMap(item);

    final id = (question['id'] ?? '').toString();
    final text = (question['text'] ?? 'Question').toString();
    final category = (question['category'] ?? 'General').toString();
    final required = question['required'] == true;

    final controller = _controllers[id];

    if (controller == null) {
      return const SizedBox.shrink();
    }

    return Card(
      elevation: 1,
      margin: const EdgeInsets.only(bottom: 13),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                CircleAvatar(
                  radius: 15,
                  backgroundColor: const Color(0xFFEAF0F7),
                  child: Text(
                    '${index + 1}',
                    style: const TextStyle(
                      color: navy,
                      fontWeight: FontWeight.bold,
                      fontSize: 12,
                    ),
                  ),
                ),
                const SizedBox(width: 9),
                Expanded(
                  child: Text(
                    category,
                    style: TextStyle(
                      color: Colors.grey.shade700,
                      fontSize: 12,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
                if (required)
                  const Text(
                    'Required',
                    style: TextStyle(color: Colors.red, fontSize: 11),
                  ),
              ],
            ),
            const SizedBox(height: 12),
            Text(
              text,
              style: const TextStyle(
                color: navy,
                fontWeight: FontWeight.w600,
                fontSize: 15,
              ),
            ),
            const SizedBox(height: 12),
            if (question['type'] == 'choice' &&
                question['options'] is List) ...[
              DropdownButtonFormField<String>(
                initialValue: (question['options'] as List)
                        .map((option) => option.toString())
                        .contains(controller.text)
                    ? controller.text
                    : null,
                decoration: InputDecoration(
                  hintText: 'Choose an answer',
                  filled: true,
                  fillColor: const Color(0xFFF8F9FB),
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(10),
                  ),
                ),
                items: (question['options'] as List)
                    .map((option) => DropdownMenuItem<String>(
                          value: option.toString(),
                          child: Text(option.toString()),
                        ))
                    .toList(),
                onChanged: _saving
                    ? null
                    : (value) => controller.text = value ?? '',
              ),
            ] else
              TextField(
                controller: controller,
                enabled: !_saving,
                keyboardType: question['type'] == 'number'
                    ? TextInputType.number
                    : TextInputType.multiline,
                minLines: question['type'] == 'number' ? 1 : 2,
                maxLines: question['type'] == 'number' ? 1 : 5,
                textCapitalization: TextCapitalization.sentences,
                decoration: InputDecoration(
                  hintText: question['type'] == 'number'
                      ? 'Enter a number'
                      : 'Enter your answer here...',
                  filled: true,
                  fillColor: const Color(0xFFF8F9FB),
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(10),
                  ),
                  enabledBorder: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(10),
                    borderSide: BorderSide(color: Colors.grey.shade300),
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }

  bool _validateCurrentQuestion() {
    if (_questions.isEmpty ||
        _currentQuestionIndex >= _questions.length) {
      return true;
    }

    final question = _asMap(_questions[_currentQuestionIndex]);
    final id = (question['id'] ?? '').toString();
    final answer = _controllers[id]?.text.trim() ?? '';

    if (question['required'] == true && answer.isEmpty) {
      _message(
        'Please answer this question before continuing.',
        error: true,
      );
      return false;
    }

    return true;
  }

  Widget _buildContent() {
    if (_questions.isEmpty) {
      return Column(
        children: [
          _buildCompletenessCard(),
          Card(
            child: Padding(
              padding: const EdgeInsets.all(18),
              child: Column(
                children: [
                  const Icon(Icons.assignment_outlined, size: 40, color: navy),
                  const SizedBox(height: 12),
                  const Text(
                    'No questionnaire questions are available.',
                    textAlign: TextAlign.center,
                    style: TextStyle(fontWeight: FontWeight.bold),
                  ),
                  const SizedBox(height: 8),
                  const Text(
                    'Complete and save the project profile to generate '
                    'domain-specific questions.',
                    textAlign: TextAlign.center,
                  ),
                  const SizedBox(height: 12),
                  OutlinedButton.icon(
                    onPressed: _loadData,
                    icon: const Icon(Icons.refresh),
                    label: const Text('Refresh'),
                  ),
                ],
              ),
            ),
          ),
        ],
      );
    }

    final questionCount = _questions.length;
    final isLastQuestion = _currentQuestionIndex == questionCount - 1;
    final progress = (_currentQuestionIndex + 1) / questionCount;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _buildCompletenessCard(),
        const SizedBox(height: 18),
        const Text(
          'Project Questions',
          style: TextStyle(
            color: navy,
            fontSize: 18,
            fontWeight: FontWeight.bold,
          ),
        ),
        const SizedBox(height: 5),
        Text(
          'Questions are selected for your project domain. Take them one '
          'at a time; your previous answers stay saved on this screen.',
          style: TextStyle(color: Colors.grey.shade700, height: 1.4),
        ),
        const SizedBox(height: 16),
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Text(
              'QUESTION ${_currentQuestionIndex + 1} OF $questionCount',
              style: const TextStyle(
                color: navy,
                fontWeight: FontWeight.bold,
                fontSize: 12,
                letterSpacing: 0.7,
              ),
            ),
            Text(
              '${(progress * 100).round()}% complete',
              style: TextStyle(
                color: Colors.grey.shade700,
                fontSize: 12,
              ),
            ),
          ],
        ),
        const SizedBox(height: 8),
        ClipRRect(
          borderRadius: BorderRadius.circular(10),
          child: LinearProgressIndicator(
            value: progress,
            minHeight: 8,
            backgroundColor: Colors.grey.shade200,
            color: blue,
          ),
        ),
        const SizedBox(height: 14),
        _buildQuestionCard(
          _questions[_currentQuestionIndex],
          _currentQuestionIndex,
        ),
        const SizedBox(height: 8),
        Row(
          children: [
            if (_currentQuestionIndex > 0)
              Expanded(
                child: OutlinedButton.icon(
                  onPressed: _saving
                      ? null
                      : () => setState(() => _currentQuestionIndex--),
                  icon: const Icon(Icons.arrow_back),
                  label: const Text('Back'),
                  style: OutlinedButton.styleFrom(
                    foregroundColor: navy,
                    padding: const EdgeInsets.symmetric(vertical: 14),
                  ),
                ),
              ),
            if (_currentQuestionIndex > 0) const SizedBox(width: 10),
            Expanded(
              child: ElevatedButton.icon(
                onPressed: _saving
                    ? null
                    : () {
                        if (!_validateCurrentQuestion()) return;
                        if (!isLastQuestion) {
                          setState(() => _currentQuestionIndex++);
                        } else {
                          _saveAnswers();
                        }
                      },
                icon: Icon(
                  isLastQuestion ? Icons.save_outlined : Icons.arrow_forward,
                ),
                label: Text(
                  isLastQuestion ? 'Save All Answers' : 'Next Question',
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
        const SizedBox(height: 10),
        SizedBox(
          width: double.infinity,
          child: OutlinedButton.icon(
            onPressed: _saving ? null : _openRiskAnalysis,
            icon: const Icon(Icons.analytics_outlined),
            label: const Text('Continue to Project Risk Analysis'),
            style: OutlinedButton.styleFrom(
              foregroundColor: navy,
              side: const BorderSide(color: navy),
              padding: const EdgeInsets.symmetric(vertical: 14),
            ),
          ),
        ),
        const SizedBox(height: 25),
      ],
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
          'Adaptive Questionnaire',
          style: TextStyle(fontWeight: FontWeight.bold),
        ),
        actions: [
          IconButton(
            tooltip: 'Refresh',
            onPressed: _loading || _saving ? null : _loadData,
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
                      'Unable to load questionnaire',
                      style: TextStyle(
                        fontWeight: FontWeight.bold,
                        fontSize: 17,
                      ),
                    ),
                    const SizedBox(height: 8),
                    Text(_error!, textAlign: TextAlign.center),
                    const SizedBox(height: 14),
                    ElevatedButton.icon(
                      onPressed: _loadData,
                      icon: const Icon(Icons.refresh),
                      label: const Text('Try Again'),
                    ),
                  ],
                ),
              ),
            )
          : RefreshIndicator(
              onRefresh: _loadData,
              child: ListView(
                padding: const EdgeInsets.all(16),
                physics: const AlwaysScrollableScrollPhysics(),
                children: [
                  Card(
                    elevation: 1,
                    child: Padding(
                      padding: const EdgeInsets.all(16),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Row(
                            children: [
                              Icon(
                                Icons.psychology_outlined,
                                color: navy,
                                size: 27,
                              ),
                              SizedBox(width: 10),
                              Expanded(
                                child: Text(
                                  'ProjectShield Project Intelligence',
                                  style: TextStyle(
                                    color: navy,
                                    fontWeight: FontWeight.bold,
                                    fontSize: 16,
                                  ),
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 10),
                          Text(
                            'These questions are selected according '
                            'to your project domain. Your answers help '
                            'build a clearer project profile.',
                            style: TextStyle(
                              color: Colors.grey.shade700,
                              height: 1.4,
                            ),
                          ),
                          const SizedBox(height: 12),
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 12,
                              vertical: 9,
                            ),
                            decoration: BoxDecoration(
                              color: const Color(0xFFEAF0F7),
                              borderRadius: BorderRadius.circular(9),
                            ),
                            child: Row(
                              children: [
                                const Icon(
                                  Icons.category_outlined,
                                  color: navy,
                                  size: 19,
                                ),
                                const SizedBox(width: 8),
                                Expanded(
                                  child: Text(
                                    'Detected Domain: $_domain',
                                    style: const TextStyle(
                                      color: navy,
                                      fontWeight: FontWeight.w600,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(height: 8),
                  _buildContent(),
                  const Center(
                    child: Text(
                      'PROJECTSHIELD',
                      style: TextStyle(
                        color: navy,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ),
                ],
              ),
            ),
    );
  }
}
