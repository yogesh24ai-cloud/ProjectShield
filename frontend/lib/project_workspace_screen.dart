import 'dart:typed_data';

import 'package:material_ui/material_ui.dart';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;
import 'package:printing/printing.dart';

import 'project_api.dart';
import 'adaptive_questionnaire_screen.dart';
import 'achievement_report_screen.dart';
import 'project_profile_screen.dart';
import 'project_form_screen.dart';

class ProjectWorkspaceScreen extends StatefulWidget {
  final int projectId;

  const ProjectWorkspaceScreen({super.key, required this.projectId});

  @override
  State<ProjectWorkspaceScreen> createState() => _ProjectWorkspaceScreenState();
}

class _ProjectWorkspaceScreenState extends State<ProjectWorkspaceScreen> {
  static const Color navy = Color(0xFF14243A);
  static const Color background = Color(0xFFF5F6F3);
  static const Color blue = Color(0xFF4169A8);
  static const Color orange = Color(0xFFD58A35);
  static const Color green = Color(0xFF39836B);
  static const Color red = Color(0xFFC75D57);

  bool _loading = true;
  bool _reportLoading = false;
  bool _completionActionLoading = false;
  String? _error;
  String? _reportError;

  Map<String, dynamic> _project = {};
  String _role = 'member';

  List<dynamic> _members = [];
  List<dynamic> _tasks = [];
  List<dynamic> _monitoringHistory = [];
  List<dynamic> _notifications = [];
  List<dynamic> _completionRequests = [];

  Map<String, dynamic>? _latestMonitoring;
  Map<String, dynamic> _dashboard = {};
  Map<String, dynamic> _achievementReport = {};
  int _currentUserId = 0;

  Map<String, dynamic> _asMap(dynamic value) {
    if (value is Map) {
      return Map<String, dynamic>.from(value);
    }
    return {};
  }

  List<dynamic> _extractList(
    Map<String, dynamic> response,
    List<String> possibleKeys,
  ) {
    for (final key in possibleKeys) {
      final value = response[key];
      if (value is List) return value;
    }

    final data = response['data'];

    if (data is List) return data;

    if (data is Map) {
      final nested = Map<String, dynamic>.from(data);

      for (final key in possibleKeys) {
        final value = nested[key];
        if (value is List) return value;
      }
    }

    return [];
  }

  Map<String, dynamic>? _extractLatestMonitoring(
    Map<String, dynamic> response,
  ) {
    for (final key in ['update', 'monitoring', 'latest_update', 'latest']) {
      final value = response[key];
      if (value is Map) {
        return Map<String, dynamic>.from(value);
      }
    }

    final data = response['data'];

    if (data is Map) {
      final nested = Map<String, dynamic>.from(data);

      for (final key in ['update', 'monitoring', 'latest_update', 'latest']) {
        final value = nested[key];
        if (value is Map) {
          return Map<String, dynamic>.from(value);
        }
      }
    }

    if (response.containsKey('completion_percentage') ||
        response.containsKey('actual_budget') ||
        response.containsKey('quality_score')) {
      return response;
    }

    return null;
  }

  String _value(dynamic value, [String fallback = 'Not available']) {
    if (value == null || value.toString().trim().isEmpty) {
      return fallback;
    }
    return value.toString();
  }

  int _int(dynamic value) {
    if (value is int) return value;
    return int.tryParse(value?.toString() ?? '') ?? 0;
  }

  double _double(dynamic value) {
    if (value is num) return value.toDouble();
    return double.tryParse(value?.toString() ?? '') ?? 0;
  }

  Map<String, dynamic> get _taskCounts => _asMap(_dashboard['task_counts']);

  double get _projectProgress => _double(_dashboard['progress_percentage']);

  bool _isTaskOverdue(Map<String, dynamic> task) {
    final dueDate = task['due_date']?.toString();
    return dueDate != null &&
        dueDate.isNotEmpty &&
        dueDate.compareTo(DateTime.now().toIso8601String().substring(0, 10)) <
            0 &&
        task['status'] != 'completed';
  }

  bool get _isCompleted =>
      _value(_project['status'], '').toLowerCase() == 'completed';

  void _message(String message, {bool error = false}) {
    if (!mounted) return;

    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(message),
        backgroundColor: error ? Colors.red : Colors.green,
      ),
    );
  }

  // ============================================================
  // OPEN ADAPTIVE QUESTIONNAIRE
  // ============================================================

  Future<void> _openAdaptiveQuestionnaire() async {
    await Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) =>
            AdaptiveQuestionnaireScreen(projectId: widget.projectId),
      ),
    );

    if (!mounted) return;

    await _loadWorkspace();
  }

  Future<void> _openProjectProfile() async {
    await Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => ProjectProfileScreen(projectId: widget.projectId),
      ),
    );

    if (!mounted) return;
    await _loadWorkspace();
  }

  Future<void> _openProjectRiskAnalysis() async {
    await Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => ProjectFormScreen(projectId: widget.projectId),
      ),
    );

    if (!mounted) return;
    await _loadWorkspace();
  }

  // ============================================================
  // LOAD WORKSPACE
  // ============================================================

  Future<void> _loadWorkspace() async {
    if (!mounted) return;

    setState(() {
      _loading = true;
      _error = null;
    });

    try {
      final results = await Future.wait([
        ProjectApi.getProject(widget.projectId),
        ProjectApi.getProjectMembers(widget.projectId),
        ProjectApi.getProjectTasks(widget.projectId),
        ProjectApi.getMonitoringHistory(widget.projectId),
        ProjectApi.getLatestMonitoringUpdate(widget.projectId),
        ProjectApi.getMonitoringDashboard(widget.projectId),
        ProjectApi.getNotifications(),
        ProjectApi.getCompletionRequests(widget.projectId),
      ]);

      if (!mounted) return;

      final details = _asMap(results[0]);
      final project = _asMap(details['project'] ?? details['data']);

      final membersResponse = _asMap(results[1]);
      final tasksResponse = _asMap(results[2]);
      final historyResponse = _asMap(results[3]);
      final latestResponse = _asMap(results[4]);
      final dashboard = _asMap(results[5]);
      final allNotifications = results[6] as List<dynamic>;
      final completionRequests = results[7] as List<dynamic>;

      setState(() {
        _project = project.isNotEmpty ? project : details;

        _role = _value(
          details['my_role'] ?? details['role'],
          'member',
        ).toLowerCase();

        _members = _extractList(membersResponse, [
          'members',
          'project_members',
          'users',
          'data',
        ]);

        _tasks = _extractList(tasksResponse, [
          'tasks',
          'project_tasks',
          'data',
        ]);

        _monitoringHistory = _extractList(historyResponse, [
          'updates',
          'history',
          'monitoring_history',
          'monitoring',
          'records',
          'data',
        ]);

        _latestMonitoring = _extractLatestMonitoring(latestResponse);
        _dashboard = dashboard;
        _currentUserId = _int(dashboard['current_user_id']);
        _notifications = allNotifications.where((item) {
          final notification = _asMap(item);
          return _int(notification['project_id']) == widget.projectId;
        }).toList();
        _completionRequests = completionRequests;

        _loading = false;
      });

      if (_isCompleted) {
        await _loadAchievementReport();
      } else {
        setState(() {
          _achievementReport = {};
          _reportError = null;
          _reportLoading = false;
        });
      }
    } catch (e) {
      if (!mounted) return;

      setState(() {
        _error = e.toString();
        _loading = false;
      });
    }
  }

  // ============================================================
  // ACHIEVEMENT REPORT DATA
  // ============================================================

  Future<void> _loadAchievementReport() async {
    if (!mounted) return;

    setState(() {
      _reportLoading = true;
      _reportError = null;
    });

    try {
      final response = await ProjectApi.getAchievementReport(widget.projectId);

      if (!mounted) return;

      final outerReport = _asMap(response['report']);

      // Backend response structure:
      // response['report']['report']
      final reportData = _asMap(outerReport['report']);

      if (reportData.isEmpty) {
        throw Exception('Achievement report data is unavailable.');
      }

      setState(() {
        _achievementReport = {
          ...reportData,
          'generated_at': outerReport['generated_at'],
          'generated_by_name': outerReport['generated_by_name'],
          'report_id': outerReport['id'],
        };
        _reportLoading = false;
      });
    } catch (e) {
      if (!mounted) return;

      setState(() {
        _reportError = e.toString();
        _reportLoading = false;
      });
    }
  }

  Map<String, dynamic> get _evaluation =>
      _asMap(_achievementReport['overall_evaluation']);

  Map<String, dynamic> get _components => _asMap(_evaluation['components']);

  Map<String, dynamic> get _weights => _asMap(_evaluation['weights']);

  Map<String, dynamic> get _teamExecution =>
      _asMap(_achievementReport['team_execution']);

  Map<String, dynamic> get _riskMonitoring =>
      _asMap(_achievementReport['risk_and_monitoring']);

  List<dynamic> get _contributions {
    final value = _achievementReport['individual_contributions'];
    return value is List ? value : [];
  }

  List<dynamic> get _recommendations {
    final value = _achievementReport['recommendations'];
    return value is List ? value : [];
  }

  Map<String, dynamic>? get _latestCompletionRequest {
    if (_completionRequests.isEmpty) return null;

    final requests =
        _completionRequests
            .whereType<Map>()
            .map((item) => Map<String, dynamic>.from(item))
            .toList()
          ..sort((first, second) {
            final firstDate = first['requested_at']?.toString() ?? '';
            final secondDate = second['requested_at']?.toString() ?? '';
            return secondDate.compareTo(firstDate);
          });

    return requests.isEmpty ? null : requests.first;
  }

  Map<String, dynamic>? get _pendingCompletionRequest {
    for (final item in _completionRequests) {
      final request = _asMap(item);
      if (request['status'] == 'pending') return request;
    }

    return null;
  }

  Future<void> _submitCompletionRequest() async {
    final noteController = TextEditingController();
    String? note;

    try {
      note = await showDialog<String>(
        context: context,
        builder: (dialogContext) => AlertDialog(
          title: const Text('Request project completion'),
          content: TextField(
            controller: noteController,
            maxLength: 2000,
            maxLines: 3,
            decoration: const InputDecoration(
              labelText: 'Note for the project leader (optional)',
              border: OutlineInputBorder(),
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(dialogContext),
              child: const Text('Cancel'),
            ),
            ElevatedButton(
              onPressed: () =>
                  Navigator.pop(dialogContext, noteController.text.trim()),
              child: const Text('Send request'),
            ),
          ],
        ),
      );
    } finally {
      noteController.dispose();
    }

    if (note == null || !mounted) return;

    setState(() => _completionActionLoading = true);
    try {
      await ProjectApi.requestProjectCompletion(
        projectId: widget.projectId,
        requestNote: note,
      );
      if (!mounted) return;
      _message('Completion request sent to the project leader.');
      await _loadWorkspace();
    } catch (e) {
      if (mounted) _message(e.toString(), error: true);
    } finally {
      if (mounted) setState(() => _completionActionLoading = false);
    }
  }

  Future<void> _reviewCompletionRequest({
    required Map<String, dynamic> completionRequest,
    required bool approve,
  }) async {
    final requestId = _int(completionRequest['id']);
    if (requestId == 0) {
      _message('This completion request has an invalid ID.', error: true);
      return;
    }

    final result = await showDialog<Map<String, dynamic>>(
      context: context,
      barrierDismissible: false,
      builder: (_) => _CompletionReviewDialog(approval: approve),
    );

    if (result == null || !mounted) return;

    setState(() => _completionActionLoading = true);
    try {
      if (approve) {
        await ProjectApi.approveCompletionRequest(
          projectId: widget.projectId,
          requestId: requestId,
          evaluation: result,
        );
        if (!mounted) return;
        _message('Completion approved. The achievement report is ready.');
      } else {
        await ProjectApi.rejectCompletionRequest(
          projectId: widget.projectId,
          requestId: requestId,
          reviewNote: result['review_note'] as String,
        );
        if (!mounted) return;
        _message('Completion request rejected with feedback.');
      }

      await _loadWorkspace();
    } catch (e) {
      if (mounted) _message(e.toString(), error: true);
    } finally {
      if (mounted) setState(() => _completionActionLoading = false);
    }
  }

  Future<void> _openAchievementReportScreen() async {
    await Navigator.push<void>(
      context,
      MaterialPageRoute(
        builder: (_) => AchievementReportScreen(projectId: widget.projectId),
      ),
    );
    if (mounted) await _loadAchievementReport();
  }

  // ============================================================
  // ADD TEAM MEMBER
  // ============================================================

  Future<void> _addMember() async {
    final email = await showDialog<String>(
      context: context,
      barrierDismissible: false,
      builder: (_) => const _AddMemberDialog(),
    );

    if (email == null || !mounted) return;

    try {
      await ProjectApi.addProjectMember(
        projectId: widget.projectId,
        email: email,
      );

      if (!mounted) return;

      _message('Team member added successfully.');
      await _loadWorkspace();
    } catch (e) {
      if (!mounted) return;
      _message(e.toString(), error: true);
    }
  }

  // ============================================================
  // CREATE TASK
  // ============================================================

  Future<void> _createTask() async {
    if (_members.isEmpty) {
      _message('Add a team member before creating tasks.', error: true);
      return;
    }

    final result = await showDialog<Map<String, dynamic>>(
      context: context,
      barrierDismissible: false,
      builder: (_) => _CreateTaskDialog(members: _members),
    );

    if (result == null || !mounted) return;

    final title = (result['title'] ?? '').toString();
    final description = (result['description'] ?? '').toString();
    final assignedTo = result['assignedTo'] as int?;
    final priority = (result['priority'] ?? 'medium').toString();
    final startDate = (result['startDate'] ?? '').toString();
    final dueDate = (result['dueDate'] ?? '').toString();
    final complexity = result['complexity'] is int
        ? result['complexity'] as int
        : int.tryParse(result['complexity']?.toString() ?? '') ?? 3;

    if (title.trim().isEmpty || assignedTo == null) return;

    try {
      await ProjectApi.createTask(
        projectId: widget.projectId,
        title: title,
        description: description,
        assignedTo: assignedTo,
        priority: priority,
        startDate: startDate.isEmpty ? null : startDate,
        dueDate: dueDate.isEmpty ? null : dueDate,
        complexity: complexity,
      );

      if (!mounted) return;

      _message('Task created successfully.');
      await _loadWorkspace();
    } catch (e) {
      if (!mounted) return;
      _message(e.toString(), error: true);
    }
  }

  // ============================================================
  // UPDATE TASK STATUS
  // ============================================================

  Future<void> _updateTask(Map<String, dynamic> task) async {
    const allowedStatuses = ['todo', 'in_progress', 'blocked', 'completed'];

    final currentStatus = _value(task['status'], 'todo');

    String selectedStatus = allowedStatuses.contains(currentStatus)
        ? currentStatus
        : 'todo';
    int selectedProgress = _int(task['progress']).clamp(0, 100).toInt();

    final result = await showDialog<Map<String, dynamic>>(
      context: context,
      builder: (dialogContext) {
        return StatefulBuilder(
          builder: (context, refreshDialog) {
            return AlertDialog(
              title: const Text('Update Task'),
              content: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  DropdownButtonFormField<String>(
                    initialValue: selectedStatus,
                    decoration: const InputDecoration(
                      labelText: 'Task status',
                      border: OutlineInputBorder(),
                    ),
                    items: const [
                      DropdownMenuItem(
                        value: 'todo',
                        child: Text('Not Started'),
                      ),
                      DropdownMenuItem(
                        value: 'in_progress',
                        child: Text('In Progress'),
                      ),
                      DropdownMenuItem(
                        value: 'blocked',
                        child: Text('Blocked'),
                      ),
                      DropdownMenuItem(
                        value: 'completed',
                        child: Text('Completed'),
                      ),
                    ],
                    onChanged: (value) {
                      refreshDialog(() {
                        selectedStatus = value ?? 'todo';
                        if (selectedStatus == 'completed') {
                          selectedProgress = 100;
                        } else if (selectedStatus == 'todo' ||
                            selectedStatus == 'blocked') {
                          selectedProgress = 0;
                        } else if (selectedProgress == 0 ||
                            selectedProgress == 100) {
                          selectedProgress = 50;
                        }
                      });
                    },
                  ),
                  const SizedBox(height: 18),
                  Text('Progress: $selectedProgress%'),
                  Slider(
                    value: selectedProgress.toDouble(),
                    min: 0,
                    max: 100,
                    divisions: 20,
                    label: '$selectedProgress%',
                    onChanged: (value) {
                      refreshDialog(() {
                        selectedProgress = value.round();
                        if (selectedProgress == 100) {
                          selectedStatus = 'completed';
                        } else if (selectedProgress == 0) {
                          selectedStatus = 'todo';
                        } else if (selectedStatus != 'blocked') {
                          selectedStatus = 'in_progress';
                        }
                      });
                    },
                  ),
                ],
              ),
              actions: [
                TextButton(
                  onPressed: () => Navigator.pop(dialogContext),
                  child: const Text('Cancel'),
                ),
                ElevatedButton(
                  onPressed: () => Navigator.pop(dialogContext, {
                    'status': selectedStatus,
                    'progress': selectedProgress,
                  }),
                  child: const Text('Save'),
                ),
              ],
            );
          },
        );
      },
    );

    if (result == null || !mounted) return;

    try {
      await ProjectApi.updateTask(taskId: _int(task['id']), updates: result);

      if (!mounted) return;

      _message('Task updated successfully.');
      await _loadWorkspace();
    } catch (e) {
      if (!mounted) return;
      _message(e.toString(), error: true);
    }
  }

  // ============================================================
  // PROJECT MONITORING
  // ============================================================

  Future<void> _addMonitoring() async {
    final result = await showDialog<Map<String, String>>(
      context: context,
      barrierDismissible: false,
      builder: (_) => const _AddMonitoringDialog(),
    );

    if (result == null || !mounted) return;

    final budget = (result['budget'] ?? '').trim();
    final completion = (result['completion'] ?? '').trim();
    final quality = (result['quality'] ?? '').trim();
    final delay = (result['delay'] ?? '').trim();
    final notes = (result['notes'] ?? '').trim();
    final workCompleted = (result['workCompleted'] ?? '').trim();
    final workInProgress = (result['workInProgress'] ?? '').trim();
    final blockers = (result['blockers'] ?? '').trim();
    final resourceIssues = (result['resourceIssues'] ?? '').trim();
    final delayInformation = (result['delayInformation'] ?? '').trim();

    if ([
      budget,
      completion,
      quality,
      delay,
      notes,
      workCompleted,
      workInProgress,
      blockers,
      resourceIssues,
      delayInformation,
    ].every((value) => value.isEmpty)) {
      _message('Enter at least one monitoring value.', error: true);
      return;
    }

    final budgetValue = budget.isEmpty ? null : double.tryParse(budget);
    final completionValue = completion.isEmpty
        ? null
        : double.tryParse(completion);
    final qualityValue = quality.isEmpty ? null : double.tryParse(quality);
    final delayValue = delay.isEmpty ? null : int.tryParse(delay);

    if ((budget.isNotEmpty && budgetValue == null) ||
        (completion.isNotEmpty && completionValue == null) ||
        (quality.isNotEmpty && qualityValue == null) ||
        (delay.isNotEmpty && delayValue == null)) {
      _message('Please enter valid numeric values.', error: true);
      return;
    }

    if (completionValue != null &&
        (completionValue < 0 || completionValue > 100)) {
      _message('Completion must be between 0 and 100.', error: true);
      return;
    }

    if (qualityValue != null && (qualityValue < 1 || qualityValue > 5)) {
      _message('Quality score must be between 1 and 5.', error: true);
      return;
    }

    try {
      await ProjectApi.createMonitoringUpdate(
        projectId: widget.projectId,
        actualBudget: budgetValue,
        completionPercentage: completionValue,
        qualityScore: qualityValue,
        scheduleDelayDays: delayValue,
        workCompleted: workCompleted.isEmpty ? null : workCompleted,
        workInProgress: workInProgress.isEmpty ? null : workInProgress,
        blockers: blockers.isEmpty ? null : blockers,
        resourceIssues: resourceIssues.isEmpty ? null : resourceIssues,
        delayInformation: delayInformation.isEmpty ? null : delayInformation,
        remarks: notes.isEmpty ? null : notes,
      );

      if (!mounted) return;

      _message('Monitoring update saved.');
      await _loadWorkspace();
    } catch (e) {
      if (!mounted) return;
      _message(e.toString(), error: true);
    }
  }

  // ============================================================
  // PDF GENERATION
  // ============================================================

  String _pdfText(dynamic value, [String fallback = 'Not available']) {
    if (value == null || value.toString().trim().isEmpty) {
      return fallback;
    }
    return value.toString();
  }

  String _pdfScore(dynamic value) {
    if (value == null) return 'Not assessed';
    return '${_pdfText(value)} / 100';
  }

  pw.Widget _pdfHeading(String text) {
    return pw.Padding(
      padding: const pw.EdgeInsets.only(top: 16, bottom: 7),
      child: pw.Text(
        text,
        style: pw.TextStyle(fontSize: 15, fontWeight: pw.FontWeight.bold),
      ),
    );
  }

  pw.Widget _pdfRow(String label, dynamic value) {
    return pw.Padding(
      padding: const pw.EdgeInsets.symmetric(vertical: 4),
      child: pw.Row(
        crossAxisAlignment: pw.CrossAxisAlignment.start,
        children: [
          pw.SizedBox(
            width: 155,
            child: pw.Text(
              label,
              style: pw.TextStyle(fontWeight: pw.FontWeight.bold, fontSize: 9),
            ),
          ),
          pw.Expanded(
            child: pw.Text(
              _pdfText(value),
              style: const pw.TextStyle(fontSize: 9),
            ),
          ),
        ],
      ),
    );
  }

  Future<Uint8List> _createAchievementPdf() async {
    final pdf = pw.Document();

    final project = _asMap(_achievementReport['project']);
    final objectives = _asMap(_achievementReport['objectives_assessment']);
    final latest = _asMap(_riskMonitoring['latest_monitoring_update']);
    final explanations = _asMap(_evaluation['explanations']);
    final taskSummary = _asMap(_achievementReport['task_summary']);
    final achievements = _achievementReport['important_achievements'] is List
        ? _achievementReport['important_achievements'] as List<dynamic>
        : <dynamic>[];

    pdf.addPage(
      pw.MultiPage(
        pageFormat: PdfPageFormat.a4,
        margin: const pw.EdgeInsets.all(35),
        header: (context) => pw.Container(
          alignment: pw.Alignment.centerRight,
          padding: const pw.EdgeInsets.only(bottom: 8),
          child: pw.Text(
            'PROJECTSHIELD',
            style: pw.TextStyle(
              fontWeight: pw.FontWeight.bold,
              fontSize: 11,
              color: PdfColors.blueGrey800,
            ),
          ),
        ),
        footer: (context) => pw.Container(
          alignment: pw.Alignment.center,
          padding: const pw.EdgeInsets.only(top: 10),
          child: pw.Column(
            children: [
              pw.Text(
                'DEPT OF CSE[AI&ML], DR TTIT KGF',
                style: const pw.TextStyle(fontSize: 8),
              ),
              pw.SizedBox(height: 4),
              pw.Text(
                'Page ${context.pageNumber} of ${context.pagesCount}',
                style: const pw.TextStyle(fontSize: 8),
              ),
            ],
          ),
        ),
        build: (context) => [
          pw.SizedBox(height: 15),
          pw.Center(
            child: pw.Text(
              'PROJECT ACHIEVEMENT REPORT',
              style: pw.TextStyle(
                fontSize: 20,
                fontWeight: pw.FontWeight.bold,
                color: PdfColors.blueGrey900,
              ),
            ),
          ),
          pw.SizedBox(height: 5),
          pw.Center(
            child: pw.Text(
              _pdfText(_achievementReport['report_title']),
              style: const pw.TextStyle(fontSize: 10),
            ),
          ),

          _pdfHeading('1. Project Overview'),
          _pdfRow('Project Name', project['name']),
          _pdfRow('Description', project['description']),
          _pdfRow('Project ID', project['id']),
          _pdfRow('Status', project['status']),
          _pdfRow('Objectives', project['objectives']),
          _pdfRow('Scope', project['scope']),
          _pdfRow('Planned Start Date', project['planned_start_date']),
          _pdfRow('Planned End Date', project['planned_end_date']),
          _pdfRow('Planned Budget', project['planned_budget']),
          _pdfRow(
            'Planned Duration',
            project['planned_duration_months'] == null
                ? null
                : '${project['planned_duration_months']} months',
          ),

          _pdfHeading('2. Overall Project Evaluation'),
          _pdfRow(
            'Overall Project Score',
            _pdfScore(_evaluation['overall_score']),
          ),
          _pdfRow(
            'Data Completeness',
            '${_pdfText(_evaluation['data_completeness'], '0')}%',
          ),
          _pdfRow(
            'Objectives Score',
            _pdfScore(_components['objectives_score']),
          ),
          _pdfRow('Objectives explanation', explanations['objectives_score']),
          _pdfRow('Planning Score', _pdfScore(_components['planning_score'])),
          _pdfRow('Planning explanation', explanations['planning_score']),
          _pdfRow('Execution Score', _pdfScore(_components['execution_score'])),
          _pdfRow('Execution explanation', explanations['execution_score']),
          _pdfRow(
            'Final Quality Score',
            _pdfScore(_components['final_quality_score']),
          ),
          _pdfRow(
            'Final Quality explanation',
            explanations['final_quality_score'],
          ),
          _pdfRow(
            'Collaboration Score',
            _pdfScore(_components['collaboration_score']),
          ),
          _pdfRow(
            'Collaboration explanation',
            explanations['collaboration_score'],
          ),
          _pdfRow('Overall score explanation', explanations['overall_score']),
          _pdfRow(
            'Evaluation Weights',
            'Objectives ${_weights['objectives_score']}%, '
                'Planning ${_weights['planning_score']}%, '
                'Execution ${_weights['execution_score']}%, '
                'Final Quality ${_weights['final_quality_score']}%, '
                'Collaboration ${_weights['collaboration_score']}%',
          ),
          _pdfRow('Provisional Evaluation', _evaluation['provisional']),

          _pdfHeading('3. Objectives Assessment'),
          _pdfRow('Assessment Score', objectives['score']),
          _pdfRow('Assessment Status', objectives['status']),
          _pdfRow('Assessment Method', objectives['assessment_method']),

          _pdfHeading('4. Team Execution'),
          _pdfRow('Total Tasks', _teamExecution['task_count']),
          _pdfRow('Completed Tasks', _teamExecution['completed_tasks']),
          _pdfRow('Execution Score', _teamExecution['execution_score']),
          _pdfRow('Completion Score', _teamExecution['completion_score']),
          _pdfRow('Progress Score', _teamExecution['progress_score']),
          _pdfRow('Deadline Score', _teamExecution['deadline_score']),
          _pdfRow('Quality Score', _teamExecution['quality_score']),
          _pdfRow('Data Completeness', _teamExecution['data_completeness']),

          _pdfHeading('5. Task Summary and Achievements'),
          _pdfRow('Total Tasks', taskSummary['total']),
          _pdfRow('Completed Tasks', taskSummary['completed']),
          _pdfRow('In Progress', taskSummary['in_progress']),
          _pdfRow('Pending', taskSummary['pending']),
          _pdfRow('Blocked', taskSummary['blocked']),
          _pdfRow('Overdue', taskSummary['overdue']),
          if (achievements.isEmpty)
            pw.Text('No completed task achievements were recorded.')
          else
            ...achievements.map((item) {
              final achievement = _asMap(item);
              return pw.Bullet(
                text:
                    '${_pdfText(achievement['title'])} - '
                    '${_pdfText(achievement['completed_by'], 'Team member')}',
              );
            }),

          _pdfHeading('6. Individual Team Contributions'),
          ..._contributions.expand((item) {
            final member = _asMap(item);
            final tasks = member['tasks'] is List
                ? member['tasks'] as List
                : <dynamic>[];

            return [
              pw.Container(
                padding: const pw.EdgeInsets.all(8),
                margin: const pw.EdgeInsets.only(top: 8, bottom: 5),
                decoration: pw.BoxDecoration(
                  border: pw.Border.all(color: PdfColors.grey400),
                ),
                child: pw.Column(
                  crossAxisAlignment: pw.CrossAxisAlignment.start,
                  children: [
                    pw.Text(
                      _pdfText(member['full_name'], 'Team Member'),
                      style: pw.TextStyle(
                        fontWeight: pw.FontWeight.bold,
                        fontSize: 11,
                      ),
                    ),
                    pw.SizedBox(height: 5),
                    pw.Text(
                      'Role: ${_pdfText(member['role'])}',
                      style: const pw.TextStyle(fontSize: 9),
                    ),
                    pw.Text(
                      'Email: ${_pdfText(member['email'])}',
                      style: const pw.TextStyle(fontSize: 9),
                    ),
                    pw.Text(
                      'Execution Score: ${_pdfText(member['execution_score'])}',
                      style: const pw.TextStyle(fontSize: 9),
                    ),
                    pw.Text(
                      'Completed Tasks: ${_pdfText(member['completed_tasks'])} / ${_pdfText(member['task_count'])}',
                      style: const pw.TextStyle(fontSize: 9),
                    ),
                    pw.Text(
                      'Quality: ${_pdfText(member['quality_score'])} | '
                      'Deadline: ${_pdfText(member['deadline_score'])} | '
                      'Progress: ${_pdfText(member['progress_score'])}',
                      style: const pw.TextStyle(fontSize: 9),
                    ),
                    pw.Text(
                      'Completion: ${_pdfText(member['completion_score'])} | '
                      'Data Completeness: ${_pdfText(member['data_completeness'])}',
                      style: const pw.TextStyle(fontSize: 9),
                    ),
                    if (tasks.isNotEmpty) ...[
                      pw.SizedBox(height: 6),
                      pw.Text(
                        'Assigned Tasks',
                        style: pw.TextStyle(
                          fontWeight: pw.FontWeight.bold,
                          fontSize: 9,
                        ),
                      ),
                      ...tasks.map((taskItem) {
                        final task = _asMap(taskItem);
                        return pw.Padding(
                          padding: const pw.EdgeInsets.only(left: 8, top: 3),
                          child: pw.Text(
                            '- ${_pdfText(task['title'])} | '
                            'Status: ${_pdfText(task['status'])} | '
                            'Progress: ${_pdfText(task['progress'])}% | '
                            'Quality: ${_pdfText(task['quality_score'])}',
                            style: const pw.TextStyle(fontSize: 8),
                          ),
                        );
                      }),
                    ],
                  ],
                ),
              ),
            ];
          }),

          _pdfHeading('7. Risk and Project Monitoring'),
          _pdfRow(
            'Monitoring Updates',
            _riskMonitoring['monitoring_update_count'],
          ),
          _pdfRow('Actual Budget', latest['actual_budget']),
          _pdfRow(
            'Completion Percentage',
            latest['completion_percentage'] == null
                ? null
                : '${latest['completion_percentage']}%',
          ),
          _pdfRow('Quality Score', latest['quality_score']),
          _pdfRow(
            'Schedule Delay',
            latest['schedule_delay_days'] == null
                ? null
                : '${latest['schedule_delay_days']} days',
          ),
          _pdfRow('Monitoring Notes', latest['notes']),
          _pdfRow('Monitoring Date', latest['created_at']),
          _pdfRow('Budget Comparison', _riskMonitoring['budget_comparison']),
          _pdfRow(
            'Risk Prediction Information',
            _riskMonitoring['risk_prediction_note'],
          ),

          _pdfHeading('8. Recommendations'),
          if (_recommendations.isEmpty)
            pw.Text(
              'No additional recommendations recorded.',
              style: const pw.TextStyle(fontSize: 9),
            )
          else
            ..._recommendations.map(
              (item) => pw.Padding(
                padding: const pw.EdgeInsets.only(bottom: 5),
                child: pw.Text(
                  '- ${item.toString()}',
                  style: const pw.TextStyle(fontSize: 9),
                ),
              ),
            ),

          _pdfHeading('9. Completion Notes'),
          pw.Text(
            _pdfText(
              _achievementReport['completion_notes'],
              'No completion notes recorded.',
            ),
            style: const pw.TextStyle(fontSize: 9),
          ),

          pw.SizedBox(height: 20),
          pw.Divider(),
          pw.Center(
            child: pw.Text(
              'Generated by ProjectShield - Intelligent Project Risk Prediction and Management System',
              textAlign: pw.TextAlign.center,
              style: const pw.TextStyle(fontSize: 8),
            ),
          ),
        ],
      ),
    );

    return pdf.save();
  }

  Future<void> _printAchievementReport() async {
    if (_achievementReport.isEmpty) return;

    try {
      final bytes = await _createAchievementPdf();

      await Printing.layoutPdf(
        onLayout: (format) async => bytes,
        name: 'ProjectShield_Achievement_Report.pdf',
      );
    } catch (e) {
      if (!mounted) return;
      _message('Unable to open PDF: $e', error: true);
    }
  }

  Future<void> _shareAchievementReport() async {
    if (_achievementReport.isEmpty) return;

    try {
      final bytes = await _createAchievementPdf();

      await Printing.sharePdf(
        bytes: bytes,
        filename: 'ProjectShield_Achievement_Report.pdf',
      );
    } catch (e) {
      if (!mounted) return;
      _message('Unable to share PDF: $e', error: true);
    }
  }

  // ============================================================
  // UI COMPONENTS
  // ============================================================

  Widget _sectionTitle(String title, IconData icon, {Widget? action}) {
    return Padding(
      padding: const EdgeInsets.only(top: 22, bottom: 12),
      child: Row(
        children: [
          Icon(icon, color: navy),
          const SizedBox(width: 9),
          Expanded(
            child: Text(
              title,
              style: const TextStyle(
                color: navy,
                fontSize: 18,
                fontWeight: FontWeight.bold,
              ),
            ),
          ),
          ?action,
        ],
      ),
    );
  }

  Widget _infoCard(String label, String value, IconData icon) {
    final cardWidth = ((MediaQuery.sizeOf(context).width - 48) / 2).clamp(
      136.0,
      220.0,
    );

    return SizedBox(
      width: cardWidth,
      child: Card(
        elevation: 0,
        margin: EdgeInsets.zero,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 10),
          child: Row(
            children: [
              Icon(icon, color: blue, size: 20),
              const SizedBox(width: 8),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      value,
                      style: const TextStyle(
                        fontWeight: FontWeight.bold,
                        fontSize: 17,
                        color: navy,
                      ),
                    ),
                    Text(
                      label,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        color: Colors.grey.shade600,
                        fontSize: 11,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _detailRow(String label, dynamic value) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 6),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Expanded(
            child: Text(label, style: TextStyle(color: Colors.grey.shade700)),
          ),
          const SizedBox(width: 12),
          Flexible(
            child: Text(
              _value(value),
              textAlign: TextAlign.end,
              style: const TextStyle(fontWeight: FontWeight.w600),
            ),
          ),
        ],
      ),
    );
  }

  Widget _scoreCard(
    String title,
    dynamic score,
    dynamic weight, {
    String? explanation,
  }) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              title,
              style: TextStyle(color: Colors.grey.shade700, fontSize: 12),
            ),
            const SizedBox(height: 7),
            Text(
              score == null
                  ? 'Not assessed'
                  : '${_double(score).toStringAsFixed(2)}%',
              style: const TextStyle(
                color: navy,
                fontSize: 17,
                fontWeight: FontWeight.bold,
              ),
            ),
            if (weight != null)
              Text(
                'Weight: ${_value(weight)}%',
                style: TextStyle(color: Colors.grey.shade600, fontSize: 11),
              ),
            if (explanation != null) ...[
              const SizedBox(height: 6),
              Text(
                explanation,
                style: TextStyle(color: Colors.grey.shade600, fontSize: 10),
              ),
            ],
          ],
        ),
      ),
    );
  }

  // ============================================================
  // PROJECT OVERVIEW
  // ============================================================

  Widget _buildOverview() {
    final progress = _projectProgress;
    final counts = _taskCounts;
    final insights = _dashboard['insights'] is List
        ? _dashboard['insights'] as List<dynamic>
        : <dynamic>[];

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Card(
          elevation: 1,
          child: Padding(
            padding: const EdgeInsets.all(18),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  _value(_project['name'], 'Project'),
                  style: const TextStyle(
                    color: navy,
                    fontSize: 21,
                    fontWeight: FontWeight.bold,
                  ),
                ),
                const SizedBox(height: 8),
                Text(
                  _value(_project['description'], 'No project description.'),
                  style: TextStyle(color: Colors.grey.shade700),
                ),
                const SizedBox(height: 15),
                Row(
                  children: [
                    const Icon(Icons.person_outline, size: 18),
                    const SizedBox(width: 6),
                    Text('Your role: ${_role.toUpperCase()}'),
                  ],
                ),
                const SizedBox(height: 8),
                Row(
                  children: [
                    const Icon(Icons.flag_outlined, size: 18),
                    const SizedBox(width: 6),
                    Text(
                      'Status: ${_value(_dashboard['project_status'] ?? _project['status'], 'active').replaceAll('_', ' ').toUpperCase()}',
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                Row(
                  children: [
                    const Icon(Icons.date_range_outlined, size: 18),
                    const SizedBox(width: 6),
                    Expanded(
                      child: Text(
                        'Start: ${_value(_dashboard['planned_start_date'] ?? _project['planned_start_date'])}  •  Expected completion: ${_value(_dashboard['planned_end_date'] ?? _project['planned_end_date'])}',
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 10),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            _infoCard(
              'Team Members',
              '${_members.length}',
              Icons.people_outline,
            ),
            _infoCard(
              'Total Tasks',
              '${_int(counts['total'])}',
              Icons.task_alt,
            ),
            _infoCard(
              'Completed Tasks',
              '${_int(counts['completed'])}',
              Icons.check_circle_outline,
            ),
            _infoCard(
              'Pending Tasks',
              '${_int(counts['pending'])}',
              Icons.pending_actions_outlined,
            ),
            _infoCard(
              'In Progress',
              '${_int(counts['in_progress'])}',
              Icons.timelapse_outlined,
            ),
            _infoCard(
              'Overdue Tasks',
              '${_int(counts['overdue'])}',
              Icons.warning_amber_outlined,
            ),
          ],
        ),
        const SizedBox(height: 12),
        Card(
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  'Overall Project Progress',
                  style: TextStyle(fontWeight: FontWeight.bold, color: navy),
                ),
                const SizedBox(height: 12),
                LinearProgressIndicator(
                  value: (progress / 100).clamp(0.0, 1.0),
                  minHeight: 9,
                  backgroundColor: Colors.grey.shade200,
                  color: green,
                ),
                const SizedBox(height: 8),
                Text('${progress.toStringAsFixed(1)}% average task progress'),
                const SizedBox(height: 6),
                Text(
                  _value(_dashboard['progress_rule']),
                  style: TextStyle(color: Colors.grey.shade700, fontSize: 12),
                ),
              ],
            ),
          ),
        ),
        if (insights.isNotEmpty) ...[
          const SizedBox(height: 10),
          Card(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text(
                    'Monitoring Insights',
                    style: TextStyle(fontWeight: FontWeight.bold, color: navy),
                  ),
                  const SizedBox(height: 8),
                  ...insights.map((item) {
                    final insight = _asMap(item);
                    final severity = _value(insight['severity'], 'info');
                    final color = severity == 'danger'
                        ? red
                        : severity == 'warning'
                        ? orange
                        : blue;
                    return Padding(
                      padding: const EdgeInsets.symmetric(vertical: 5),
                      child: Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Icon(Icons.info_outline, color: color, size: 18),
                          const SizedBox(width: 8),
                          Expanded(child: Text(_value(insight['message']))),
                        ],
                      ),
                    );
                  }),
                ],
              ),
            ),
          ),
        ],
      ],
    );
  }

  Widget _buildNotifications() {
    if (_notifications.isEmpty) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _sectionTitle('Project Notifications', Icons.notifications_outlined),
          const Card(
            child: Padding(
              padding: EdgeInsets.all(14),
              child: Text('No project notifications yet.'),
            ),
          ),
        ],
      );
    }

    final visible = _notifications.take(5);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _sectionTitle('Project Notifications', Icons.notifications_outlined),
        ...visible.map((item) {
          final notification = _asMap(item);
          final isRead = notification['is_read'] == true;
          return Card(
            child: ListTile(
              leading: Icon(
                isRead ? Icons.notifications_none : Icons.notifications_active,
                color: isRead ? Colors.grey : orange,
              ),
              title: Text(
                _value(notification['title'], 'Project update'),
                style: TextStyle(
                  fontWeight: isRead ? FontWeight.normal : FontWeight.bold,
                  color: navy,
                ),
              ),
              subtitle: Text(
                '${_value(notification['message'])}\n'
                '${_value(notification['created_at'])}',
              ),
              isThreeLine: true,
              onTap: isRead
                  ? null
                  : () async {
                      try {
                        await ProjectApi.markNotificationRead(
                          _int(notification['id']),
                        );
                        await _loadWorkspace();
                      } catch (e) {
                        if (mounted) _message(e.toString(), error: true);
                      }
                    },
            ),
          );
        }),
      ],
    );
  }

  Widget _buildCompletionWorkflow() {
    final pending = _pendingCompletionRequest;
    final latest = _latestCompletionRequest;

    if (_isCompleted) {
      return Card(
        child: ListTile(
          leading: const Icon(Icons.check_circle, color: green),
          title: const Text('Project completion approved'),
          subtitle: const Text('The achievement report is ready to view.'),
          trailing: IconButton(
            tooltip: 'View achievement report',
            onPressed: _openAchievementReportScreen,
            icon: const Icon(Icons.open_in_new),
          ),
        ),
      );
    }

    if (pending != null) {
      final requester = _value(
        pending['requester_name'] ?? pending['requested_by_name'],
        'A team member',
      );
      final requestNote = _value(pending['request_note'], 'No note was added.');

      return Card(
        child: Padding(
          padding: const EdgeInsets.all(15),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  const Icon(Icons.pending_actions, color: orange),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      _role == 'leader'
                          ? 'Review request from $requester'
                          : 'Completion request awaiting leader review',
                      style: const TextStyle(
                        color: navy,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 8),
              Text(requestNote),
              const SizedBox(height: 4),
              Text(
                'Submitted ${_value(pending['requested_at'])}',
                style: TextStyle(color: Colors.grey.shade600, fontSize: 12),
              ),
              if (_role == 'leader') ...[
                const SizedBox(height: 12),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    FilledButton.icon(
                      onPressed: _completionActionLoading
                          ? null
                          : () => _reviewCompletionRequest(
                              completionRequest: pending,
                              approve: true,
                            ),
                      icon: const Icon(Icons.check),
                      label: const Text('Review & approve'),
                      style: FilledButton.styleFrom(backgroundColor: green),
                    ),
                    OutlinedButton.icon(
                      onPressed: _completionActionLoading
                          ? null
                          : () => _reviewCompletionRequest(
                              completionRequest: pending,
                              approve: false,
                            ),
                      icon: const Icon(Icons.close),
                      label: const Text('Reject'),
                      style: OutlinedButton.styleFrom(foregroundColor: red),
                    ),
                  ],
                ),
              ],
            ],
          ),
        ),
      );
    }

    final latestWasRejected = latest?['status'] == 'rejected';

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(15),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Icon(
                  latestWasRejected
                      ? Icons.info_outline
                      : Icons.workspace_premium_outlined,
                  color: latestWasRejected ? orange : blue,
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    latestWasRejected
                        ? 'Previous request was rejected'
                        : 'Ready to request project completion?',
                    style: const TextStyle(
                      color: navy,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ),
              ],
            ),
            if (latestWasRejected) ...[
              const SizedBox(height: 8),
              Text(
                _value(
                  latest?['review_note'],
                  'The request was rejected. Ask the leader for clarification.',
                ),
              ),
            ] else ...[
              const SizedBox(height: 8),
              const Text(
                'A team member can ask the leader to review the project. '
                'The project is not completed until the leader approves.',
              ),
            ],
            if (_role != 'leader') ...[
              const SizedBox(height: 12),
              FilledButton.icon(
                onPressed: _completionActionLoading
                    ? null
                    : _submitCompletionRequest,
                icon: const Icon(Icons.send_outlined),
                label: Text(
                  latestWasRejected
                      ? 'Submit another request'
                      : 'Request review',
                ),
                style: FilledButton.styleFrom(backgroundColor: navy),
              ),
            ],
          ],
        ),
      ),
    );
  }

  // ============================================================
  // PROJECT INFORMATION & ADAPTIVE QUESTIONNAIRE
  // ============================================================

  Widget _buildAdaptiveQuestionnaireCard() {
    return Card(
      elevation: 1,
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Row(
              children: [
                Icon(Icons.assignment_outlined, color: navy, size: 27),
                SizedBox(width: 10),
                Expanded(
                  child: Text(
                    'Project Information',
                    style: TextStyle(
                      color: navy,
                      fontSize: 17,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 10),
            Text(
              'Complete your project profile and answer questions '
              'adapted to your project idea and domain. This information '
              'helps ProjectShield understand your project and evaluate '
              'its completeness.',
              style: TextStyle(color: Colors.grey.shade700, height: 1.4),
            ),
            const SizedBox(height: 15),
            SizedBox(
              width: double.infinity,
              child: ElevatedButton.icon(
                onPressed: _openProjectProfile,
                icon: const Icon(Icons.edit_note_outlined),
                label: const Text('Edit Project Profile'),
                style: ElevatedButton.styleFrom(
                  backgroundColor: blue,
                  foregroundColor: Colors.white,
                  padding: const EdgeInsets.symmetric(vertical: 13),
                ),
              ),
            ),
            const SizedBox(height: 10),
            SizedBox(
              width: double.infinity,
              child: OutlinedButton.icon(
                onPressed: _openAdaptiveQuestionnaire,
                icon: const Icon(Icons.quiz_outlined),
                label: const Text('Open Adaptive Questionnaire'),
                style: OutlinedButton.styleFrom(
                  foregroundColor: navy,
                  side: const BorderSide(color: navy),
                  padding: const EdgeInsets.symmetric(vertical: 13),
                ),
              ),
            ),
            const SizedBox(height: 10),
            SizedBox(
              width: double.infinity,
              child: ElevatedButton.icon(
                onPressed: _openProjectRiskAnalysis,
                icon: const Icon(Icons.analytics_outlined),
                label: const Text('Project Risk Analysis'),
                style: ElevatedButton.styleFrom(
                  backgroundColor: Colors.green.shade700,
                  foregroundColor: Colors.white,
                  padding: const EdgeInsets.symmetric(vertical: 13),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  // ============================================================
  // TEAM MEMBERS
  // ============================================================

  List<Map<String, dynamic>> _tasksForMember(dynamic memberId) {
    final id = _int(memberId);
    return _tasks
        .map(_asMap)
        .where((task) => _int(task['assigned_to']) == id)
        .toList();
  }

  bool _canUpdateTask(Map<String, dynamic> task) {
    return _role == 'leader' || _int(task['assigned_to']) == _currentUserId;
  }

  Widget _buildMembers() {
    return Column(
      children: [
        if (_role == 'leader')
          Align(
            alignment: Alignment.centerRight,
            child: ElevatedButton.icon(
              onPressed: _addMember,
              icon: const Icon(Icons.person_add_alt_1),
              label: const Text('Add Member'),
              style: ElevatedButton.styleFrom(
                backgroundColor: navy,
                foregroundColor: Colors.white,
              ),
            ),
          ),
        if (_members.isEmpty)
          const Text('No team members found.')
        else
          ..._members.map((item) {
            final member = _asMap(item);
            final isLeader = member['role'] == 'leader';
            final fullName = _value(member['full_name'], 'User');
            final assignedTasks = _tasksForMember(member['id']);
            final memberProgress = assignedTasks.isEmpty
                ? 0
                : (assignedTasks.fold<int>(
                            0,
                            (sum, task) => sum + _int(task['progress']),
                          ) /
                          assignedTasks.length)
                      .round();
            final overdueCount = assignedTasks.where(_isTaskOverdue).length;

            return Card(
              child: Padding(
                padding: const EdgeInsets.all(8),
                child: Column(
                  children: [
                    ListTile(
                      leading: CircleAvatar(
                        backgroundColor: const Color(0xFFEAF0F7),
                        child: Text(
                          fullName.substring(0, 1).toUpperCase(),
                          style: const TextStyle(
                            color: navy,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                      ),
                      title: Text(
                        fullName,
                        style: const TextStyle(fontWeight: FontWeight.bold),
                      ),
                      subtitle: Text(
                        '${_value(member['email'])}\n'
                        '${assignedTasks.length} assigned task(s) • '
                        '$memberProgress% average progress • '
                        '$overdueCount overdue',
                      ),
                      isThreeLine: true,
                      trailing: Chip(
                        label: Text(
                          isLeader ? 'LEADER' : 'MEMBER',
                          style: const TextStyle(fontSize: 10),
                        ),
                        backgroundColor: isLeader
                            ? const Color(0xFFEAF0F7)
                            : const Color(0xFFE7F4EA),
                      ),
                    ),
                    if (assignedTasks.isNotEmpty)
                      ...assignedTasks.map((task) {
                        final overdue = _isTaskOverdue(task);
                        return ListTile(
                          dense: true,
                          leading: Icon(
                            overdue
                                ? Icons.warning_amber_outlined
                                : Icons.task_alt,
                            color: overdue ? red : blue,
                          ),
                          title: Text(_value(task['title'])),
                          subtitle: Text(
                            '${_value(task['status']).replaceAll('_', ' ')} • '
                            '${_int(task['progress'])}% • '
                            'Due ${_value(task['due_date'])}'
                            '${overdue ? ' • OVERDUE' : ''}',
                            style: TextStyle(color: overdue ? red : null),
                          ),
                          trailing: _canUpdateTask(task)
                              ? IconButton(
                                  tooltip: 'Update task progress',
                                  onPressed: () => _updateTask(task),
                                  icon: const Icon(Icons.edit_outlined),
                                )
                              : null,
                        );
                      }),
                  ],
                ),
              ),
            );
          }),
      ],
    );
  }

  // ============================================================
  // TASK MANAGEMENT
  // ============================================================

  Widget _buildTasks() {
    return Column(
      children: [
        if (_role == 'leader')
          Align(
            alignment: Alignment.centerRight,
            child: ElevatedButton.icon(
              onPressed: _createTask,
              icon: const Icon(Icons.add),
              label: const Text('Create Task'),
              style: ElevatedButton.styleFrom(
                backgroundColor: navy,
                foregroundColor: Colors.white,
              ),
            ),
          ),
        if (_tasks.isEmpty)
          const Padding(
            padding: EdgeInsets.all(18),
            child: Text('No tasks created yet.'),
          )
        else
          ..._tasks.map((item) {
            final task = _asMap(item);
            final status = _value(task['status'], 'todo');
            final progress = _int(task['progress']);
            final overdue = _isTaskOverdue(task);

            return Card(
              child: Padding(
                padding: const EdgeInsets.all(14),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Expanded(
                          child: Text(
                            _value(task['title']),
                            style: const TextStyle(
                              fontWeight: FontWeight.bold,
                              color: navy,
                              fontSize: 15,
                            ),
                          ),
                        ),
                        if (_canUpdateTask(task))
                          PopupMenuButton<String>(
                            tooltip: 'Update task',
                            onSelected: (_) => _updateTask(task),
                            itemBuilder: (context) => const [
                              PopupMenuItem(
                                value: 'update',
                                child: Text('Update Status and Progress'),
                              ),
                            ],
                          ),
                      ],
                    ),
                    if ((task['description'] ?? '').toString().isNotEmpty)
                      Text(
                        task['description'].toString(),
                        style: TextStyle(color: Colors.grey.shade700),
                      ),
                    const SizedBox(height: 10),
                    Wrap(
                      spacing: 12,
                      runSpacing: 8,
                      children: [
                        Text(
                          'Status: ${status == 'todo' ? 'Not Started' : status.replaceAll('_', ' ')}',
                        ),
                        Text(
                          'Priority: ${_value(task['priority']).toUpperCase()}',
                        ),
                        Text(
                          'Assigned: ${_value(task['assigned_member_name'])}',
                        ),
                        if (overdue)
                          const Text(
                            'OVERDUE',
                            style: TextStyle(
                              color: red,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                      ],
                    ),
                    const SizedBox(height: 12),
                    LinearProgressIndicator(
                      value: (progress / 100).clamp(0.0, 1.0),
                      minHeight: 7,
                    ),
                    const SizedBox(height: 6),
                    Text('$progress% completed'),
                    if (task['start_date'] != null)
                      Text('Start: ${task['start_date']}'),
                    if (task['due_date'] != null)
                      Text(
                        'Due: ${task['due_date']}',
                        style: TextStyle(color: overdue ? red : null),
                      ),
                  ],
                ),
              ),
            );
          }),
      ],
    );
  }

  // ============================================================
  // PROJECT MONITORING
  // ============================================================

  Widget _buildMonitoring() {
    final latest = _latestMonitoring;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Align(
          alignment: Alignment.centerRight,
          child: ElevatedButton.icon(
            onPressed: _addMonitoring,
            icon: const Icon(Icons.add_chart),
            label: const Text('Record Update'),
            style: ElevatedButton.styleFrom(
              backgroundColor: navy,
              foregroundColor: Colors.white,
            ),
          ),
        ),
        if (latest == null)
          const Card(
            child: Padding(
              padding: EdgeInsets.all(16),
              child: Text('No monitoring updates recorded yet.'),
            ),
          )
        else
          Card(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text(
                    'Latest Monitoring Information',
                    style: TextStyle(fontWeight: FontWeight.bold, color: navy),
                  ),
                  const SizedBox(height: 12),
                  _detailRow('Actual Budget', latest['actual_budget']),
                  _detailRow(
                    'Completion',
                    latest['completion_percentage'] == null
                        ? null
                        : '${latest['completion_percentage']}%',
                  ),
                  _detailRow('Quality Score', latest['quality_score']),
                  _detailRow(
                    'Schedule Delay',
                    latest['schedule_delay_days'] == null
                        ? null
                        : '${latest['schedule_delay_days']} days',
                  ),
                  _detailRow('Updated By', latest['created_by_name']),
                  if (latest['note'] != null || latest['notes'] != null)
                    _detailRow('Notes', latest['note'] ?? latest['notes']),
                  _detailRow('Work Completed', latest['work_completed']),
                  _detailRow('Work In Progress', latest['work_in_progress']),
                  _detailRow('Blockers', latest['blockers']),
                  _detailRow('Resource Issues', latest['resource_issues']),
                  _detailRow('Delay Information', latest['delay_information']),
                  _detailRow('Additional Remarks', latest['remarks']),
                ],
              ),
            ),
          ),
        _sectionTitle('Monitoring History', Icons.history),
        if (_monitoringHistory.isEmpty)
          const Text('No monitoring history available.')
        else
          ..._monitoringHistory.map((item) {
            final update = _asMap(item);

            return Card(
              child: Padding(
                padding: const EdgeInsets.all(14),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        const Icon(Icons.analytics_outlined, color: navy),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Text(
                            '${_value(update['created_by_name'])} • '
                            '${_value(update['created_at'])}',
                            style: const TextStyle(
                              color: navy,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 8),
                    _detailRow(
                      'Reported Progress',
                      update['completion_percentage'] == null
                          ? null
                          : '${update['completion_percentage']}%',
                    ),
                    _detailRow('Work Completed', update['work_completed']),
                    _detailRow('Work In Progress', update['work_in_progress']),
                    _detailRow('Blockers', update['blockers']),
                    _detailRow('Resource Issues', update['resource_issues']),
                    _detailRow(
                      'Delay Information',
                      update['delay_information'],
                    ),
                    _detailRow('Remarks', update['remarks'] ?? update['notes']),
                  ],
                ),
              ),
            );
          }),
      ],
    );
  }

  // ============================================================
  // ACHIEVEMENT REPORT - IN WORKSPACE
  // ============================================================

  Widget _buildAchievementReport() {
    if (!_isCompleted ||
        _reportLoading ||
        _reportError != null ||
        _achievementReport.isEmpty) {
      return _buildDetailedAchievementReport();
    }

    final score = _evaluation['overall_score'];
    final scoreText = score == null
        ? 'Not available'
        : '${_double(score).toStringAsFixed(2)} / 100';

    return Column(
      children: [
        Card(
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  _value(_asMap(_achievementReport['project'])['name']),
                  style: const TextStyle(
                    color: navy,
                    fontSize: 18,
                    fontWeight: FontWeight.bold,
                  ),
                ),
                const SizedBox(height: 8),
                Text('Overall score: $scoreText'),
                Text(
                  'Data completeness: '
                  '${_value(_evaluation['data_completeness'], '0')}%',
                ),
                Text(
                  _evaluation['provisional'] == true
                      ? 'This evaluation is provisional because some scores are missing.'
                      : 'All evaluation categories have recorded scores.',
                ),
                const SizedBox(height: 12),
                SizedBox(
                  width: double.infinity,
                  child: FilledButton.icon(
                    onPressed: _openAchievementReportScreen,
                    icon: const Icon(Icons.article_outlined),
                    label: const Text('Open full achievement report'),
                    style: FilledButton.styleFrom(backgroundColor: navy),
                  ),
                ),
                Row(
                  children: [
                    Expanded(
                      child: OutlinedButton.icon(
                        onPressed: _shareAchievementReport,
                        icon: const Icon(Icons.share_outlined),
                        label: const Text('Share PDF'),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: OutlinedButton.icon(
                        onPressed: _printAchievementReport,
                        icon: const Icon(Icons.print_outlined),
                        label: const Text('Save / print PDF'),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
        Card(
          child: ExpansionTile(
            title: const Text(
              'Report details in workspace',
              style: TextStyle(color: navy, fontWeight: FontWeight.w600),
            ),
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(12, 0, 12, 12),
                child: _buildDetailedAchievementReport(),
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildDetailedAchievementReport() {
    if (!_isCompleted) {
      return Card(
        child: Padding(
          padding: const EdgeInsets.all(18),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Icon(
                Icons.workspace_premium_outlined,
                color: navy,
                size: 35,
              ),
              const SizedBox(height: 10),
              const Text(
                'Project Achievement Report',
                style: TextStyle(
                  color: navy,
                  fontWeight: FontWeight.bold,
                  fontSize: 17,
                ),
              ),
              const SizedBox(height: 8),
              const Text(
                'The final achievement report becomes available after '
                'the project completion request is approved by the leader.',
              ),
              const SizedBox(height: 10),
              const Row(
                children: [
                  Icon(Icons.lock_outline, size: 17),
                  SizedBox(width: 6),
                  Text('Available after project completion'),
                ],
              ),
            ],
          ),
        ),
      );
    }

    if (_reportLoading) {
      return const Card(
        child: Padding(
          padding: EdgeInsets.all(25),
          child: Center(child: CircularProgressIndicator()),
        ),
      );
    }

    if (_reportError != null || _achievementReport.isEmpty) {
      return Card(
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Icon(Icons.description_outlined, color: navy, size: 35),
              const SizedBox(height: 10),
              const Text(
                'Achievement report could not be loaded.',
                style: TextStyle(fontWeight: FontWeight.bold),
              ),
              if (_reportError != null) ...[
                const SizedBox(height: 6),
                Text(
                  _reportError!,
                  style: TextStyle(color: Colors.red.shade700),
                ),
              ],
              const SizedBox(height: 12),
              ElevatedButton.icon(
                onPressed: _loadAchievementReport,
                icon: const Icon(Icons.refresh),
                label: const Text('Retry'),
                style: ElevatedButton.styleFrom(
                  backgroundColor: navy,
                  foregroundColor: Colors.white,
                ),
              ),
            ],
          ),
        ),
      );
    }

    final project = _asMap(_achievementReport['project']);
    final objectives = _asMap(_achievementReport['objectives_assessment']);
    final latest = _asMap(_riskMonitoring['latest_monitoring_update']);
    final explanations = _asMap(_evaluation['explanations']);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Card(
          elevation: 2,
          child: Padding(
            padding: const EdgeInsets.all(18),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Row(
                  children: [
                    Icon(Icons.workspace_premium, color: navy, size: 34),
                    SizedBox(width: 10),
                    Expanded(
                      child: Text(
                        'Project Achievement Report',
                        style: TextStyle(
                          color: navy,
                          fontWeight: FontWeight.bold,
                          fontSize: 18,
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 10),
                Text(
                  _value(
                    _achievementReport['report_title'],
                    'ProjectShield Project Achievement Report',
                  ),
                  style: TextStyle(color: Colors.grey.shade700),
                ),
                const SizedBox(height: 8),
                Text(
                  'Generated: ${_value(_achievementReport['generated_at'])}',
                  style: TextStyle(color: Colors.grey.shade600, fontSize: 12),
                ),
                Text(
                  'Generated by: ${_value(_achievementReport['generated_by_name'])}',
                  style: TextStyle(color: Colors.grey.shade600, fontSize: 12),
                ),
                const SizedBox(height: 16),
                Row(
                  children: [
                    Expanded(
                      child: ElevatedButton.icon(
                        onPressed: _shareAchievementReport,
                        icon: const Icon(Icons.share),
                        label: const Text('Share PDF'),
                        style: ElevatedButton.styleFrom(
                          backgroundColor: navy,
                          foregroundColor: Colors.white,
                        ),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: OutlinedButton.icon(
                        onPressed: _printAchievementReport,
                        icon: const Icon(Icons.print),
                        label: const Text('Save / print PDF'),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                SizedBox(
                  width: double.infinity,
                  child: TextButton.icon(
                    onPressed: _loadAchievementReport,
                    icon: const Icon(Icons.refresh),
                    label: const Text('Refresh Report'),
                  ),
                ),
              ],
            ),
          ),
        ),

        _sectionTitle('Report: Project Overview', Icons.info_outline),
        Card(
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              children: [
                _detailRow('Project Name', project['name']),
                _detailRow('Project ID', project['id']),
                _detailRow('Description', project['description']),
                _detailRow('Status', project['status']),
                _detailRow('Objectives', project['objectives']),
                _detailRow('Scope', project['scope']),
                _detailRow('Planned Start', project['planned_start_date']),
                _detailRow('Planned End', project['planned_end_date']),
                _detailRow('Planned Budget', project['planned_budget']),
                _detailRow(
                  'Planned Duration',
                  project['planned_duration_months'] == null
                      ? null
                      : '${project['planned_duration_months']} months',
                ),
              ],
            ),
          ),
        ),

        _sectionTitle('Overall Project Evaluation', Icons.assessment_outlined),
        Card(
          child: Padding(
            padding: const EdgeInsets.all(18),
            child: Column(
              children: [
                const Text(
                  'Overall Project Score',
                  style: TextStyle(color: navy, fontWeight: FontWeight.bold),
                ),
                const SizedBox(height: 8),
                Text(
                  _evaluation['overall_score'] == null
                      ? 'Not assessed'
                      : '${_double(_evaluation['overall_score']).toStringAsFixed(2)}%',
                  style: const TextStyle(
                    color: navy,
                    fontSize: 35,
                    fontWeight: FontWeight.bold,
                  ),
                ),
                const SizedBox(height: 8),
                LinearProgressIndicator(
                  value: _evaluation['overall_score'] == null
                      ? 0
                      : (_double(_evaluation['overall_score']) / 100).clamp(
                          0.0,
                          1.0,
                        ),
                  minHeight: 10,
                  color: Colors.green,
                  backgroundColor: Colors.grey.shade200,
                ),
                const SizedBox(height: 12),
                _detailRow(
                  'Data Completeness',
                  '${_value(_evaluation['data_completeness'], '0')}%',
                ),
                _detailRow(
                  'Provisional Evaluation',
                  _evaluation['provisional'] == true ? 'Yes' : 'No',
                ),
              ],
            ),
          ),
        ),

        GridView.count(
          crossAxisCount: 2,
          shrinkWrap: true,
          physics: const NeverScrollableScrollPhysics(),
          childAspectRatio: 1.6,
          children: [
            _scoreCard(
              'Objectives',
              _components['objectives_score'],
              _weights['objectives_score'],
            ),
            _scoreCard(
              'Planning',
              _components['planning_score'],
              _weights['planning_score'],
            ),
            _scoreCard(
              'Execution',
              _components['execution_score'],
              _weights['execution_score'],
            ),
            _scoreCard(
              'Final Quality',
              _components['final_quality_score'],
              _weights['final_quality_score'],
            ),
            _scoreCard(
              'Collaboration',
              _components['collaboration_score'],
              _weights['collaboration_score'],
            ),
          ],
        ),
        Card(
          child: ExpansionTile(
            title: const Text(
              'How the scores are calculated',
              style: TextStyle(color: navy, fontWeight: FontWeight.w600),
            ),
            children: [
              for (final entry in {
                'Objectives': 'objectives_score',
                'Planning': 'planning_score',
                'Execution': 'execution_score',
                'Final quality': 'final_quality_score',
                'Collaboration': 'collaboration_score',
                'Overall score': 'overall_score',
              }.entries)
                ListTile(
                  dense: true,
                  title: Text(entry.key),
                  subtitle: Text(
                    _value(
                      explanations[entry.value],
                      'No explanation is available for this saved evaluation.',
                    ),
                  ),
                ),
            ],
          ),
        ),

        _sectionTitle('Objectives Assessment', Icons.flag_outlined),
        Card(
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              children: [
                _detailRow('Assessment Score', objectives['score']),
                _detailRow('Status', objectives['status']),
                _detailRow(
                  'Assessment Method',
                  objectives['assessment_method'],
                ),
              ],
            ),
          ),
        ),

        _sectionTitle('Team Execution Performance', Icons.groups_outlined),
        Card(
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              children: [
                _detailRow('Total Tasks', _teamExecution['task_count']),
                _detailRow(
                  'Completed Tasks',
                  _teamExecution['completed_tasks'],
                ),
                _detailRow(
                  'Execution Score',
                  _teamExecution['execution_score'],
                ),
                _detailRow(
                  'Completion Score',
                  _teamExecution['completion_score'],
                ),
                _detailRow('Progress Score', _teamExecution['progress_score']),
                _detailRow('Deadline Score', _teamExecution['deadline_score']),
                _detailRow('Quality Score', _teamExecution['quality_score']),
                _detailRow(
                  'Data Completeness',
                  _teamExecution['data_completeness'],
                ),
              ],
            ),
          ),
        ),

        _sectionTitle(
          'Individual Member Contributions',
          Icons.person_search_outlined,
        ),
        if (_contributions.isEmpty)
          const Card(
            child: Padding(
              padding: EdgeInsets.all(16),
              child: Text('No individual contribution details available.'),
            ),
          )
        else
          ..._contributions.map((item) {
            final member = _asMap(item);
            final tasks = member['tasks'] is List
                ? member['tasks'] as List
                : <dynamic>[];

            return Card(
              child: ExpansionTile(
                leading: const CircleAvatar(
                  backgroundColor: Color(0xFFEAF0F7),
                  child: Icon(Icons.person, color: navy),
                ),
                title: Text(
                  _value(member['full_name'], 'Team Member'),
                  style: const TextStyle(
                    fontWeight: FontWeight.bold,
                    color: navy,
                  ),
                ),
                subtitle: Text(
                  '${_value(member['role'])} • '
                  'Execution: ${_value(member['execution_score'])}',
                ),
                children: [
                  Padding(
                    padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
                    child: Column(
                      children: [
                        _detailRow('Email', member['email']),
                        _detailRow('Role', member['role']),
                        _detailRow('Total Tasks', member['task_count']),
                        _detailRow(
                          'Completed Tasks',
                          member['completed_tasks'],
                        ),
                        _detailRow(
                          'Execution Score',
                          member['execution_score'],
                        ),
                        _detailRow('Quality Score', member['quality_score']),
                        _detailRow('Deadline Score', member['deadline_score']),
                        _detailRow('Progress Score', member['progress_score']),
                        _detailRow(
                          'Completion Score',
                          member['completion_score'],
                        ),
                        _detailRow(
                          'Data Completeness',
                          member['data_completeness'],
                        ),
                        const Divider(),
                        const Align(
                          alignment: Alignment.centerLeft,
                          child: Text(
                            'Assigned Tasks',
                            style: TextStyle(
                              fontWeight: FontWeight.bold,
                              color: navy,
                            ),
                          ),
                        ),
                        if (tasks.isEmpty)
                          const Padding(
                            padding: EdgeInsets.all(8),
                            child: Text('No task details available.'),
                          )
                        else
                          ...tasks.map((taskItem) {
                            final task = _asMap(taskItem);

                            return ListTile(
                              contentPadding: EdgeInsets.zero,
                              leading: const Icon(Icons.task_alt, color: navy),
                              title: Text(_value(task['title'])),
                              subtitle: Text(
                                'Status: ${_value(task['status'])}\n'
                                'Progress: ${_value(task['progress'])}%\n'
                                'Quality: ${_value(task['quality_score'])}\n'
                                'Due: ${_value(task['due_date'])}',
                              ),
                              isThreeLine: true,
                            );
                          }),
                      ],
                    ),
                  ),
                ],
              ),
            );
          }),

        _sectionTitle(
          'Risk and Project Monitoring',
          Icons.monitor_heart_outlined,
        ),
        Card(
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              children: [
                _detailRow('Actual Budget', latest['actual_budget']),
                _detailRow(
                  'Completion',
                  latest['completion_percentage'] == null
                      ? null
                      : '${latest['completion_percentage']}%',
                ),
                _detailRow('Quality Score', latest['quality_score']),
                _detailRow(
                  'Schedule Delay',
                  latest['schedule_delay_days'] == null
                      ? null
                      : '${latest['schedule_delay_days']} days',
                ),
                _detailRow('Monitoring Date', latest['created_at']),
                _detailRow('Monitoring Notes', latest['notes']),
                _detailRow(
                  'Budget Comparison',
                  _riskMonitoring['budget_comparison'],
                ),
                const Divider(),
                const Align(
                  alignment: Alignment.centerLeft,
                  child: Text(
                    'ML Risk Prediction Information',
                    style: TextStyle(fontWeight: FontWeight.bold, color: navy),
                  ),
                ),
                const SizedBox(height: 8),
                Text(
                  _value(
                    _riskMonitoring['risk_prediction_note'],
                    'No separate risk prediction information available.',
                  ),
                ),
              ],
            ),
          ),
        ),

        _sectionTitle('Recommendations', Icons.lightbulb_outline),
        Card(
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: _recommendations.isEmpty
                ? const Text('No recommendations recorded.')
                : Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: _recommendations.map((item) {
                      return Padding(
                        padding: const EdgeInsets.symmetric(vertical: 6),
                        child: Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            const Icon(
                              Icons.check_circle_outline,
                              color: Colors.green,
                              size: 20,
                            ),
                            const SizedBox(width: 9),
                            Expanded(child: Text(item.toString())),
                          ],
                        ),
                      );
                    }).toList(),
                  ),
          ),
        ),

        _sectionTitle('Completion Notes', Icons.notes_outlined),
        Card(
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Text(
              _value(
                _achievementReport['completion_notes'],
                'No completion notes recorded.',
              ),
            ),
          ),
        ),
      ],
    );
  }

  // ============================================================
  // MAIN SCREEN
  // ============================================================

  @override
  void initState() {
    super.initState();
    _loadWorkspace();
  }

  Widget _workspaceTab(List<Widget> sections) {
    return RefreshIndicator(
      onRefresh: _loadWorkspace,
      child: ListView(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 28),
        physics: const AlwaysScrollableScrollPhysics(),
        children: sections,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return DefaultTabController(
      length: 4,
      child: Scaffold(
        backgroundColor: background,
        appBar: AppBar(
          backgroundColor: navy,
          foregroundColor: Colors.white,
          title: Text(
            _value(_project['name'], 'Project Workspace'),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(fontWeight: FontWeight.bold),
          ),
          actions: [
            IconButton(
              tooltip: 'Refresh',
              onPressed: _loading ? null : _loadWorkspace,
              icon: const Icon(Icons.refresh),
            ),
          ],
          bottom: _loading || _error != null
              ? null
              : const TabBar(
                  isScrollable: true,
                  tabAlignment: TabAlignment.start,
                  tabs: [
                    Tab(text: 'Overview'),
                    Tab(text: 'Team & tasks'),
                    Tab(text: 'Monitoring'),
                    Tab(text: 'Report'),
                  ],
                ),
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
                      const Icon(Icons.cloud_off, color: red, size: 45),
                      const SizedBox(height: 12),
                      const Text(
                        'Unable to load project workspace',
                        style: TextStyle(
                          fontWeight: FontWeight.bold,
                          fontSize: 17,
                        ),
                      ),
                      const SizedBox(height: 8),
                      Text(_error!, textAlign: TextAlign.center),
                      const SizedBox(height: 14),
                      ElevatedButton(
                        onPressed: _loadWorkspace,
                        child: const Text('Try again'),
                      ),
                    ],
                  ),
                ),
              )
            : TabBarView(
                children: [
                  _workspaceTab([
                    _sectionTitle('Project overview', Icons.dashboard_outlined),
                    _buildOverview(),
                    _buildNotifications(),
                    _sectionTitle(
                      'Completion request',
                      Icons.workspace_premium_outlined,
                    ),
                    _buildCompletionWorkflow(),
                    _sectionTitle(
                      'Project information',
                      Icons.assignment_outlined,
                    ),
                    _buildAdaptiveQuestionnaireCard(),
                  ]),
                  _workspaceTab([
                    _sectionTitle('Team members', Icons.groups_outlined),
                    _buildMembers(),
                    _sectionTitle('Task management', Icons.task_alt),
                    _buildTasks(),
                  ]),
                  _workspaceTab([
                    _sectionTitle(
                      'Project monitoring',
                      Icons.monitor_heart_outlined,
                    ),
                    _buildMonitoring(),
                  ]),
                  _workspaceTab([
                    _sectionTitle(
                      'Achievement report',
                      Icons.workspace_premium_outlined,
                    ),
                    _buildAchievementReport(),
                  ]),
                ],
              ),
      ),
    );
  }
}

class _CompletionReviewDialog extends StatefulWidget {
  final bool approval;

  const _CompletionReviewDialog({required this.approval});

  @override
  State<_CompletionReviewDialog> createState() =>
      _CompletionReviewDialogState();
}

class _CompletionReviewDialogState extends State<_CompletionReviewDialog> {
  final _formKey = GlobalKey<FormState>();
  final _objectivesController = TextEditingController();
  final _planningController = TextEditingController();
  final _collaborationController = TextEditingController();
  final _notesController = TextEditingController();

  @override
  void dispose() {
    _objectivesController.dispose();
    _planningController.dispose();
    _collaborationController.dispose();
    _notesController.dispose();
    super.dispose();
  }

  String? _validateScore(String? input) {
    final value = input?.trim() ?? '';
    if (value.isEmpty) return null;

    final score = double.tryParse(value);
    if (score == null || !score.isFinite || score < 0 || score > 100) {
      return 'Enter a score from 0 to 100';
    }

    return null;
  }

  void _submit() {
    if (!_formKey.currentState!.validate()) return;

    if (!widget.approval) {
      Navigator.pop(context, {'review_note': _notesController.text.trim()});
      return;
    }

    final scores = <String, TextEditingController>{
      'objectives_score': _objectivesController,
      'planning_score': _planningController,
      'collaboration_score': _collaborationController,
    };
    final result = <String, dynamic>{};

    for (final entry in scores.entries) {
      final value = entry.value.text.trim();
      if (value.isNotEmpty) {
        result[entry.key] = double.parse(value);
      }
    }

    final notes = _notesController.text.trim();
    if (notes.isNotEmpty) result['notes'] = notes;
    Navigator.pop(context, result);
  }

  Widget _scoreField(String label, TextEditingController controller) {
    return TextFormField(
      controller: controller,
      keyboardType: const TextInputType.numberWithOptions(decimal: true),
      validator: _validateScore,
      decoration: InputDecoration(
        labelText: '$label (optional, 0-100)',
        border: const OutlineInputBorder(),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: Text(
        widget.approval ? 'Approve completion' : 'Reject completion request',
      ),
      content: Form(
        key: _formKey,
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              if (widget.approval) ...[
                const Text(
                  'Scores are based on the saved project data. Leave a category '
                  'blank if there is not enough information; missing categories '
                  'remain visible in the report.',
                ),
                const SizedBox(height: 12),
                _scoreField('Objectives', _objectivesController),
                const SizedBox(height: 10),
                _scoreField('Planning', _planningController),
                const SizedBox(height: 10),
                _scoreField('Collaboration', _collaborationController),
                const SizedBox(height: 10),
              ] else
                const Align(
                  alignment: Alignment.centerLeft,
                  child: Text('Tell the team what needs attention.'),
                ),
              TextFormField(
                controller: _notesController,
                maxLength: 2000,
                maxLines: 3,
                validator: widget.approval
                    ? null
                    : (value) => value == null || value.trim().isEmpty
                          ? 'Add a reason for rejection'
                          : null,
                decoration: InputDecoration(
                  labelText: widget.approval ? 'Completion notes' : 'Reason',
                  border: const OutlineInputBorder(),
                ),
              ),
            ],
          ),
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: const Text('Cancel'),
        ),
        FilledButton(
          onPressed: _submit,
          style: FilledButton.styleFrom(
            backgroundColor: widget.approval
                ? const Color(0xFF39836B)
                : const Color(0xFFC75D57),
          ),
          child: Text(widget.approval ? 'Approve & generate report' : 'Reject'),
        ),
      ],
    );
  }
}

// ============================================================
// ADD MEMBER DIALOG
// ============================================================

class _AddMemberDialog extends StatefulWidget {
  const _AddMemberDialog();

  @override
  State<_AddMemberDialog> createState() => _AddMemberDialogState();
}

class _AddMemberDialogState extends State<_AddMemberDialog> {
  final TextEditingController _emailController = TextEditingController();

  @override
  void dispose() {
    _emailController.dispose();
    super.dispose();
  }

  void _submit() {
    final email = _emailController.text.trim();

    if (email.isEmpty || !email.contains('@')) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Please enter a valid email address.'),
          backgroundColor: Colors.red,
        ),
      );
      return;
    }

    Navigator.of(context).pop(email);
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: const Text('Add Team Member'),
      content: TextField(
        controller: _emailController,
        autofocus: true,
        keyboardType: TextInputType.emailAddress,
        textInputAction: TextInputAction.done,
        onSubmitted: (_) => _submit(),
        decoration: const InputDecoration(
          labelText: 'Registered email address',
          hintText: 'Enter member email',
          border: OutlineInputBorder(),
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: const Text('Cancel'),
        ),
        ElevatedButton(onPressed: _submit, child: const Text('Add Member')),
      ],
    );
  }
}

// ============================================================
// CREATE TASK DIALOG
// ============================================================

class _CreateTaskDialog extends StatefulWidget {
  final List<dynamic> members;

  const _CreateTaskDialog({required this.members});

  @override
  State<_CreateTaskDialog> createState() => _CreateTaskDialogState();
}

class _CreateTaskDialogState extends State<_CreateTaskDialog> {
  final TextEditingController _titleController = TextEditingController();

  final TextEditingController _descriptionController = TextEditingController();
  final TextEditingController _startDateController = TextEditingController();
  final TextEditingController _dueDateController = TextEditingController();

  int? _assignedTo;
  String _priority = 'medium';
  int _complexity = 3;

  int? _memberId(dynamic member) {
    if (member is! Map) return null;

    final value = member['id'];

    if (value is int) return value;

    return int.tryParse(value?.toString() ?? '');
  }

  @override
  void initState() {
    super.initState();

    for (final member in widget.members) {
      final id = _memberId(member);

      if (id != null) {
        _assignedTo = id;
        break;
      }
    }
  }

  @override
  void dispose() {
    _titleController.dispose();
    _descriptionController.dispose();
    _startDateController.dispose();
    _dueDateController.dispose();
    super.dispose();
  }

  Future<void> _chooseDate(TextEditingController controller) async {
    final existing = DateTime.tryParse(controller.text);
    final selected = await showDatePicker(
      context: context,
      initialDate: existing ?? DateTime.now(),
      firstDate: DateTime(2000),
      lastDate: DateTime(2100),
    );
    if (selected == null || !mounted) return;

    setState(() {
      controller.text = selected.toIso8601String().substring(0, 10);
    });
  }

  void _submit() {
    final title = _titleController.text.trim();

    if (title.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Please enter a task title.')),
      );
      return;
    }

    if (_assignedTo == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Please select a team member.')),
      );
      return;
    }

    Navigator.of(context).pop(<String, dynamic>{
      'title': title,
      'description': _descriptionController.text.trim(),
      'assignedTo': _assignedTo,
      'priority': _priority,
      'complexity': _complexity,
      'startDate': _startDateController.text.trim(),
      'dueDate': _dueDateController.text.trim(),
    });
  }

  @override
  Widget build(BuildContext context) {
    final membersWithIds = widget.members
        .where((member) => _memberId(member) != null)
        .toList();

    return AlertDialog(
      title: const Text('Create New Task'),
      content: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(
              controller: _titleController,
              textInputAction: TextInputAction.next,
              decoration: const InputDecoration(
                labelText: 'Task title',
                border: OutlineInputBorder(),
              ),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: _descriptionController,
              maxLines: 2,
              decoration: const InputDecoration(
                labelText: 'Description',
                border: OutlineInputBorder(),
              ),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: _startDateController,
              readOnly: true,
              onTap: () => _chooseDate(_startDateController),
              decoration: const InputDecoration(
                labelText: 'Start date',
                hintText: 'Optional',
                border: OutlineInputBorder(),
                suffixIcon: Icon(Icons.calendar_today_outlined),
              ),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: _dueDateController,
              readOnly: true,
              onTap: () => _chooseDate(_dueDateController),
              decoration: const InputDecoration(
                labelText: 'Due date',
                hintText: 'Optional',
                border: OutlineInputBorder(),
                suffixIcon: Icon(Icons.event_outlined),
              ),
            ),
            const SizedBox(height: 12),
            DropdownButtonFormField<int>(
              initialValue: _assignedTo,
              decoration: const InputDecoration(
                labelText: 'Assign to',
                border: OutlineInputBorder(),
              ),
              items: membersWithIds.map((member) {
                final id = _memberId(member)!;

                final name = member is Map
                    ? (member['full_name'] ?? 'Team member').toString()
                    : 'Team member';

                return DropdownMenuItem<int>(value: id, child: Text(name));
              }).toList(),
              onChanged: (value) {
                setState(() => _assignedTo = value);
              },
            ),
            const SizedBox(height: 12),
            DropdownButtonFormField<String>(
              initialValue: _priority,
              decoration: const InputDecoration(
                labelText: 'Priority',
                border: OutlineInputBorder(),
              ),
              items: const [
                DropdownMenuItem(value: 'low', child: Text('Low')),
                DropdownMenuItem(value: 'medium', child: Text('Medium')),
                DropdownMenuItem(value: 'high', child: Text('High')),
                DropdownMenuItem(value: 'critical', child: Text('Critical')),
              ],
              onChanged: (value) {
                setState(() => _priority = value ?? 'medium');
              },
            ),
            const SizedBox(height: 12),
            DropdownButtonFormField<int>(
              initialValue: _complexity,
              decoration: const InputDecoration(
                labelText: 'Complexity (1-5)',
                border: OutlineInputBorder(),
              ),
              items: List.generate(
                5,
                (index) => DropdownMenuItem(
                  value: index + 1,
                  child: Text('${index + 1}'),
                ),
              ),
              onChanged: (value) {
                setState(() => _complexity = value ?? 3);
              },
            ),
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: const Text('Cancel'),
        ),
        ElevatedButton(onPressed: _submit, child: const Text('Create Task')),
      ],
    );
  }
}

// ============================================================
// ADD MONITORING DIALOG
// ============================================================

class _AddMonitoringDialog extends StatefulWidget {
  const _AddMonitoringDialog();

  @override
  State<_AddMonitoringDialog> createState() => _AddMonitoringDialogState();
}

class _AddMonitoringDialogState extends State<_AddMonitoringDialog> {
  final TextEditingController _budgetController = TextEditingController();

  final TextEditingController _completionController = TextEditingController();

  final TextEditingController _qualityController = TextEditingController();

  final TextEditingController _delayController = TextEditingController();

  final TextEditingController _notesController = TextEditingController();
  final TextEditingController _workCompletedController =
      TextEditingController();
  final TextEditingController _workInProgressController =
      TextEditingController();
  final TextEditingController _blockersController = TextEditingController();
  final TextEditingController _resourceIssuesController =
      TextEditingController();
  final TextEditingController _delayInformationController =
      TextEditingController();

  @override
  void dispose() {
    _budgetController.dispose();
    _completionController.dispose();
    _qualityController.dispose();
    _delayController.dispose();
    _notesController.dispose();
    _workCompletedController.dispose();
    _workInProgressController.dispose();
    _blockersController.dispose();
    _resourceIssuesController.dispose();
    _delayInformationController.dispose();
    super.dispose();
  }

  Widget _input(
    TextEditingController controller,
    String label,
    String hint,
    TextInputType type, {
    int maxLines = 1,
  }) {
    return TextField(
      controller: controller,
      keyboardType: type,
      maxLines: maxLines,
      decoration: InputDecoration(
        labelText: label,
        hintText: hint,
        border: const OutlineInputBorder(),
      ),
    );
  }

  void _submit() {
    Navigator.of(context).pop(<String, String>{
      'budget': _budgetController.text.trim(),
      'completion': _completionController.text.trim(),
      'quality': _qualityController.text.trim(),
      'delay': _delayController.text.trim(),
      'notes': _notesController.text.trim(),
      'workCompleted': _workCompletedController.text.trim(),
      'workInProgress': _workInProgressController.text.trim(),
      'blockers': _blockersController.text.trim(),
      'resourceIssues': _resourceIssuesController.text.trim(),
      'delayInformation': _delayInformationController.text.trim(),
    });
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: const Text('Project Monitoring Update'),
      content: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            _input(
              _budgetController,
              'Actual budget',
              'Example: 75000',
              TextInputType.number,
            ),
            const SizedBox(height: 10),
            _input(
              _completionController,
              'Completion percentage',
              '0 to 100',
              const TextInputType.numberWithOptions(decimal: true),
            ),
            const SizedBox(height: 10),
            _input(
              _qualityController,
              'Quality score (1-5)',
              'Example: 4',
              const TextInputType.numberWithOptions(decimal: true),
            ),
            const SizedBox(height: 10),
            _input(
              _delayController,
              'Schedule delay (days)',
              'Example: 5',
              TextInputType.number,
            ),
            const SizedBox(height: 10),
            _input(
              _workCompletedController,
              'Work completed',
              'What has been completed?',
              TextInputType.multiline,
              maxLines: 2,
            ),
            const SizedBox(height: 10),
            _input(
              _workInProgressController,
              'Work in progress',
              'What is being worked on now?',
              TextInputType.multiline,
              maxLines: 2,
            ),
            const SizedBox(height: 10),
            _input(
              _blockersController,
              'Problems or blockers',
              'What needs attention?',
              TextInputType.multiline,
              maxLines: 2,
            ),
            const SizedBox(height: 10),
            _input(
              _resourceIssuesController,
              'Resource-related issues',
              'People, tools, or budget constraints',
              TextInputType.multiline,
              maxLines: 2,
            ),
            const SizedBox(height: 10),
            _input(
              _delayInformationController,
              'Delay information',
              'Explain any schedule delay',
              TextInputType.multiline,
              maxLines: 2,
            ),
            const SizedBox(height: 10),
            _input(
              _notesController,
              'Additional remarks',
              'Optional notes',
              TextInputType.multiline,
              maxLines: 3,
            ),
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: const Text('Cancel'),
        ),
        ElevatedButton(onPressed: _submit, child: const Text('Save Update')),
      ],
    );
  }
}
