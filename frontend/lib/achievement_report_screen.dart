import 'package:material_ui/material_ui.dart';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;
import 'package:printing/printing.dart';

import 'project_api.dart';

class AchievementReportScreen extends StatefulWidget {
  final int projectId;

  const AchievementReportScreen({super.key, required this.projectId});

  @override
  State<AchievementReportScreen> createState() =>
      _AchievementReportScreenState();
}

class _AchievementReportScreenState extends State<AchievementReportScreen> {
  static const Color navy = Color(0xFF14243A);
  static const Color background = Color(0xFFF5F6F3);

  bool _loading = true;
  bool _pdfLoading = false;
  String? _error;

  Map<String, dynamic> _report = {};
  Map<String, dynamic> _data = {};

  @override
  void initState() {
    super.initState();
    _loadReport();
  }

  Map<String, dynamic> _map(dynamic value) {
    if (value is Map) {
      return Map<String, dynamic>.from(value);
    }
    return {};
  }

  List<dynamic> _list(dynamic value) {
    return value is List ? value : [];
  }

  String _text(dynamic value, [String fallback = 'Not available']) {
    if (value == null || value.toString().trim().isEmpty) {
      return fallback;
    }
    return value.toString();
  }

  double _number(dynamic value) {
    if (value is num) return value.toDouble();
    return double.tryParse(value?.toString() ?? '') ?? 0;
  }

  String _score(dynamic value) {
    if (value == null || value.toString().trim().isEmpty) {
      return 'Not assessed';
    }

    return '${_number(value).toStringAsFixed(2)}%';
  }

  Future<void> _loadReport() async {
    setState(() {
      _loading = true;
      _error = null;
    });

    try {
      final response = await ProjectApi.getAchievementReport(widget.projectId);

      final outerReport = _map(response['report']);
      final reportData = _map(outerReport['report']);

      if (response['status'] != 'success' || reportData.isEmpty) {
        throw Exception(
          response['message'] ?? 'Achievement report is unavailable.',
        );
      }

      if (!mounted) return;

      setState(() {
        _report = outerReport;
        _data = reportData;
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

  // ==================================================
  // PDF GENERATION
  // ==================================================

  Future<pw.Document> _createPdf() async {
    final pdf = pw.Document();

    final project = _map(_data['project']);
    final evaluation = _map(_data['overall_evaluation']);
    final components = _map(evaluation['components']);
    final explanations = _map(evaluation['explanations']);
    final team = _map(_data['team_execution']);
    final taskSummary = _map(_data['task_summary']);
    final achievements = _list(_data['important_achievements']);
    final monitoring = _map(_data['risk_and_monitoring']);
    final latest = _map(monitoring['latest_monitoring_update']);
    final contributions = _list(_data['individual_contributions']);
    final recommendations = _list(_data['recommendations']);

    pw.Widget heading(String value) {
      return pw.Padding(
        padding: const pw.EdgeInsets.only(top: 16, bottom: 8),
        child: pw.Text(
          value,
          style: pw.TextStyle(
            fontSize: 15,
            fontWeight: pw.FontWeight.bold,
            color: PdfColors.blueGrey900,
          ),
        ),
      );
    }

    pw.Widget row(String label, dynamic value) {
      return pw.Padding(
        padding: const pw.EdgeInsets.symmetric(vertical: 4),
        child: pw.Row(
          crossAxisAlignment: pw.CrossAxisAlignment.start,
          children: [
            pw.Expanded(flex: 4, child: pw.Text(label)),
            pw.Expanded(
              flex: 5,
              child: pw.Text(
                _text(value),
                textAlign: pw.TextAlign.right,
                style: pw.TextStyle(fontWeight: pw.FontWeight.bold),
              ),
            ),
          ],
        ),
      );
    }

    pdf.addPage(
      pw.MultiPage(
        pageFormat: PdfPageFormat.a4,
        margin: const pw.EdgeInsets.all(36),
        build: (context) => [
          pw.Container(
            width: double.infinity,
            padding: const pw.EdgeInsets.all(18),
            decoration: const pw.BoxDecoration(color: PdfColors.blueGrey900),
            child: pw.Column(
              crossAxisAlignment: pw.CrossAxisAlignment.start,
              children: [
                pw.Text(
                  'PROJECTSHIELD',
                  style: pw.TextStyle(
                    color: PdfColors.white,
                    fontSize: 12,
                    fontWeight: pw.FontWeight.bold,
                  ),
                ),
                pw.SizedBox(height: 8),
                pw.Text(
                  _text(_data['report_title'], 'Project Achievement Report'),
                  style: pw.TextStyle(
                    color: PdfColors.white,
                    fontSize: 20,
                    fontWeight: pw.FontWeight.bold,
                  ),
                ),
              ],
            ),
          ),

          heading('1. Project Overview'),
          row('Project Name', project['name']),
          row('Project ID', project['id']),
          row('Status', project['status']),
          row('Description', project['description']),
          row('Objectives', project['objectives']),
          row('Scope', project['scope']),
          row('Planned Start', project['planned_start_date']),
          row('Planned End', project['planned_end_date']),
          row('Planned Budget', project['planned_budget']),
          row('Planned Duration (months)', project['planned_duration_months']),
          row('Generated On', _report['generated_at']),
          row('Generated By', _report['generated_by_name']),

          heading('2. Overall Project Evaluation'),
          pw.Container(
            padding: const pw.EdgeInsets.all(14),
            decoration: pw.BoxDecoration(
              border: pw.Border.all(color: PdfColors.blueGrey300),
              borderRadius: pw.BorderRadius.circular(8),
            ),
            child: pw.Column(
              children: [
                pw.Text(
                  _score(evaluation['overall_score']),
                  style: pw.TextStyle(
                    fontSize: 28,
                    fontWeight: pw.FontWeight.bold,
                    color: PdfColors.blueGrey900,
                  ),
                ),
                pw.Text('Overall Project Score'),
              ],
            ),
          ),
          row('Objectives (15%)', _score(components['objectives_score'])),
          row('Objectives explanation', explanations['objectives_score']),
          row('Planning (15%)', _score(components['planning_score'])),
          row('Planning explanation', explanations['planning_score']),
          row('Execution (40%)', _score(components['execution_score'])),
          row('Execution explanation', explanations['execution_score']),
          row('Final Quality (20%)', _score(components['final_quality_score'])),
          row('Final Quality explanation', explanations['final_quality_score']),
          row('Collaboration (10%)', _score(components['collaboration_score'])),
          row('Collaboration explanation', explanations['collaboration_score']),
          row('Overall score explanation', explanations['overall_score']),
          row('Data Completeness', evaluation['data_completeness']),
          row('Provisional Evaluation', evaluation['provisional']),

          heading('3. Team Execution'),
          row('Team Execution Score', team['execution_score']),
          row('Total Tasks', team['task_count']),
          row('Completed Tasks', team['completed_tasks']),
          row('Completion Score', team['completion_score']),
          row('Progress Score', team['progress_score']),
          row('Deadline Score', team['deadline_score']),
          row('Quality Score', team['quality_score']),

          heading('4. Task Summary and Achievements'),
          row('Total Tasks', taskSummary['total']),
          row('Completed Tasks', taskSummary['completed']),
          row('In Progress', taskSummary['in_progress']),
          row('Pending', taskSummary['pending']),
          row('Blocked', taskSummary['blocked']),
          row('Overdue', taskSummary['overdue']),
          if (achievements.isEmpty)
            pw.Text('No completed task achievements were recorded.')
          else
            ...achievements.map((item) {
              final achievement = _map(item);
              return pw.Bullet(
                text:
                    '${_text(achievement['title'])} - '
                    '${_text(achievement['completed_by'], 'Team member')}',
              );
            }),

          heading('5. Individual Contributions'),
          ...contributions.map((item) {
            final member = _map(item);
            final tasks = _list(member['tasks']);

            return pw.Column(
              crossAxisAlignment: pw.CrossAxisAlignment.start,
              children: [
                pw.Container(
                  margin: const pw.EdgeInsets.only(top: 10),
                  padding: const pw.EdgeInsets.all(10),
                  decoration: const pw.BoxDecoration(color: PdfColors.grey200),
                  child: pw.Text(
                    _text(member['full_name']),
                    style: pw.TextStyle(fontWeight: pw.FontWeight.bold),
                  ),
                ),
                row('Role', member['role']),
                row('Execution Score', member['execution_score']),
                row('Quality Score', member['quality_score']),
                row('Deadline Score', member['deadline_score']),
                row('Completed Tasks', member['completed_tasks']),
                row('Total Tasks', member['task_count']),
                if (tasks.isNotEmpty)
                  pw.Padding(
                    padding: const pw.EdgeInsets.only(top: 5),
                    child: pw.Text(
                      'Tasks: ${tasks.map((task) => _text(_map(task)['title'])).join(', ')}',
                    ),
                  ),
              ],
            );
          }),

          heading('6. Risk and Monitoring'),
          row('Monitoring Updates', monitoring['monitoring_update_count']),
          row('Actual Budget', latest['actual_budget']),
          row(
            'Completion',
            latest['completion_percentage'] == null
                ? null
                : '${latest['completion_percentage']}%',
          ),
          row('Quality Score', latest['quality_score']),
          row(
            'Schedule Delay',
            latest['schedule_delay_days'] == null
                ? null
                : '${latest['schedule_delay_days']} days',
          ),
          row('Monitoring Date', latest['created_at']),
          row('Monitoring Notes', latest['notes']),
          pw.Padding(
            padding: const pw.EdgeInsets.only(top: 8),
            child: pw.Text(
              _text(monitoring['risk_prediction_note']),
              style: const pw.TextStyle(fontSize: 9),
            ),
          ),

          heading('7. Recommendations'),
          if (recommendations.isEmpty)
            pw.Text('No recommendations recorded.')
          else
            ...recommendations.map(
              (item) => pw.Padding(
                padding: const pw.EdgeInsets.only(bottom: 6),
                child: pw.Bullet(text: item.toString()),
              ),
            ),

          heading('8. Completion Notes'),
          pw.Text(_text(_data['completion_notes'], 'No completion notes.')),

          pw.SizedBox(height: 28),
          pw.Divider(),
          pw.Center(
            child: pw.Text(
              'DEPT OF CSE[AI&ML], DR TTIT KGF',
              style: pw.TextStyle(fontSize: 9, fontWeight: pw.FontWeight.bold),
            ),
          ),
        ],
      ),
    );

    return pdf;
  }

  Future<void> _sharePdf() async {
    if (_pdfLoading) return;

    setState(() => _pdfLoading = true);

    try {
      final pdf = await _createPdf();
      final bytes = await pdf.save();

      await Printing.sharePdf(
        bytes: bytes,
        filename: 'ProjectShield_Achievement_Report_${widget.projectId}.pdf',
      );
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Unable to generate PDF: $e'),
            backgroundColor: Colors.red,
          ),
        );
      }
    } finally {
      if (mounted) {
        setState(() => _pdfLoading = false);
      }
    }
  }

  Future<void> _printPdf() async {
    if (_pdfLoading) return;

    setState(() => _pdfLoading = true);

    try {
      final pdf = await _createPdf();

      await Printing.layoutPdf(onLayout: (format) async => pdf.save());
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Unable to open PDF: $e'),
            backgroundColor: Colors.red,
          ),
        );
      }
    } finally {
      if (mounted) {
        setState(() => _pdfLoading = false);
      }
    }
  }

  // ==================================================
  // SCREEN WIDGETS
  // ==================================================

  Widget _sectionTitle(String title, IconData icon) {
    return Padding(
      padding: const EdgeInsets.only(top: 22, bottom: 10),
      child: Row(
        children: [
          Icon(icon, color: navy),
          const SizedBox(width: 9),
          Expanded(
            child: Text(
              title,
              style: const TextStyle(
                fontSize: 18,
                color: navy,
                fontWeight: FontWeight.bold,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _scoreCard(String title, dynamic value, IconData icon) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Icon(icon, color: navy, size: 22),
            const SizedBox(height: 10),
            Text(
              _score(value),
              style: const TextStyle(
                color: navy,
                fontWeight: FontWeight.bold,
                fontSize: 20,
              ),
            ),
            Text(
              title,
              style: TextStyle(color: Colors.grey.shade700, fontSize: 12),
            ),
          ],
        ),
      ),
    );
  }

  Widget _detailCard(List<Widget> children) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(children: children),
      ),
    );
  }

  Widget _detailRow(String label, dynamic value) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 7),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Expanded(
            child: Text(label, style: TextStyle(color: Colors.grey.shade700)),
          ),
          const SizedBox(width: 12),
          Flexible(
            child: Text(
              _text(value),
              textAlign: TextAlign.end,
              style: const TextStyle(fontWeight: FontWeight.w600),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildProjectOverview() {
    final project = _map(_data['project']);

    return _detailCard([
      _detailRow('Project Name', project['name']),
      _detailRow('Project ID', project['id']),
      _detailRow('Status', project['status']),
      _detailRow('Description', project['description']),
      _detailRow('Objectives', project['objectives']),
      _detailRow('Scope', project['scope']),
      _detailRow('Planned Start', project['planned_start_date']),
      _detailRow('Planned End', project['planned_end_date']),
      _detailRow('Planned Budget', project['planned_budget']),
      _detailRow(
        'Planned Duration (months)',
        project['planned_duration_months'],
      ),
      _detailRow('Generated On', _report['generated_at']),
      _detailRow('Generated By', _report['generated_by_name']),
    ]);
  }

  Widget _buildEvaluation() {
    final evaluation = _map(_data['overall_evaluation']);
    final components = _map(evaluation['components']);
    final explanations = _map(evaluation['explanations']);
    const categories = {
      'Objectives': 'objectives_score',
      'Planning': 'planning_score',
      'Execution': 'execution_score',
      'Final quality': 'final_quality_score',
      'Collaboration': 'collaboration_score',
    };

    return Column(
      children: [
        Card(
          color: const Color(0xFFEAF0F7),
          child: Padding(
            padding: const EdgeInsets.all(22),
            child: Center(
              child: Column(
                children: [
                  const Text(
                    'OVERALL PROJECT SCORE',
                    style: TextStyle(
                      color: navy,
                      fontWeight: FontWeight.bold,
                      letterSpacing: 1,
                    ),
                  ),
                  const SizedBox(height: 8),
                  Text(
                    _score(evaluation['overall_score']),
                    style: const TextStyle(
                      color: navy,
                      fontSize: 36,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                  Text(
                    evaluation['provisional'] == true
                        ? 'Provisional Evaluation'
                        : 'Final Evaluation',
                  ),
                ],
              ),
            ),
          ),
        ),
        GridView.count(
          crossAxisCount: 2,
          shrinkWrap: true,
          physics: const NeverScrollableScrollPhysics(),
          childAspectRatio: 1.55,
          children: [
            _scoreCard(
              'Objectives · 15%',
              components['objectives_score'],
              Icons.flag_outlined,
            ),
            _scoreCard(
              'Planning · 15%',
              components['planning_score'],
              Icons.event_note,
            ),
            _scoreCard(
              'Execution · 40%',
              components['execution_score'],
              Icons.trending_up,
            ),
            _scoreCard(
              'Final Quality · 20%',
              components['final_quality_score'],
              Icons.verified_outlined,
            ),
            _scoreCard(
              'Collaboration · 10%',
              components['collaboration_score'],
              Icons.groups_outlined,
            ),
            _scoreCard(
              'Data Completeness',
              evaluation['data_completeness'],
              Icons.fact_check_outlined,
            ),
          ],
        ),
        Card(
          child: ExpansionTile(
            title: const Text(
              'How the evaluation is calculated',
              style: TextStyle(color: navy, fontWeight: FontWeight.w600),
            ),
            children: [
              ...categories.entries.map(
                (entry) => ListTile(
                  dense: true,
                  title: Text(entry.key),
                  subtitle: Text(
                    _text(
                      explanations[entry.value],
                      'No explanation is available for this saved evaluation.',
                    ),
                  ),
                ),
              ),
              ListTile(
                dense: true,
                title: const Text('Overall score'),
                subtitle: Text(
                  _text(
                    explanations['overall_score'],
                    'No explanation is available for this saved evaluation.',
                  ),
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildTeamExecution() {
    final team = _map(_data['team_execution']);

    return _detailCard([
      _detailRow('Team Execution Score', _score(team['execution_score'])),
      _detailRow('Total Tasks', team['task_count']),
      _detailRow('Completed Tasks', team['completed_tasks']),
      _detailRow('Completion Score', _score(team['completion_score'])),
      _detailRow('Progress Score', _score(team['progress_score'])),
      _detailRow('Deadline Score', _score(team['deadline_score'])),
      _detailRow('Quality Score', _score(team['quality_score'])),
      _detailRow('Data Completeness', _score(team['data_completeness'])),
    ]);
  }

  Widget _buildTaskSummary() {
    final summary = _map(_data['task_summary']);
    final achievements = _list(_data['important_achievements']);

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            _detailRow('Total Tasks', summary['total']),
            _detailRow('Completed', summary['completed']),
            _detailRow('In Progress', summary['in_progress']),
            _detailRow('Pending', summary['pending']),
            _detailRow('Blocked', summary['blocked']),
            _detailRow('Overdue', summary['overdue']),
            const Divider(height: 24),
            const Text(
              'Important achievements',
              style: TextStyle(color: navy, fontWeight: FontWeight.bold),
            ),
            const SizedBox(height: 8),
            if (achievements.isEmpty)
              const Text('No completed task achievements were recorded.')
            else
              ...achievements.map((item) {
                final achievement = _map(item);
                return ListTile(
                  contentPadding: EdgeInsets.zero,
                  dense: true,
                  leading: const Icon(Icons.task_alt, color: Color(0xFF39836B)),
                  title: Text(_text(achievement['title'])),
                  subtitle: Text(
                    'Completed by '
                    '${_text(achievement['completed_by'], 'Team member')}',
                  ),
                );
              }),
          ],
        ),
      ),
    );
  }

  Widget _buildContributions() {
    final contributions = _list(_data['individual_contributions']);

    if (contributions.isEmpty) {
      return const Card(
        child: Padding(
          padding: EdgeInsets.all(16),
          child: Text('No individual contribution records found.'),
        ),
      );
    }

    return Column(
      children: contributions.map((item) {
        final member = _map(item);
        final tasks = _list(member['tasks']);
        final name = _text(member['full_name'], 'Team Member');

        return Card(
          margin: const EdgeInsets.only(bottom: 12),
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    const CircleAvatar(
                      backgroundColor: Color(0xFFEAF0F7),
                      child: Icon(Icons.person, color: navy),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            name,
                            style: const TextStyle(
                              color: navy,
                              fontWeight: FontWeight.bold,
                              fontSize: 16,
                            ),
                          ),
                          Text(
                            _text(member['role']).toUpperCase(),
                            style: TextStyle(
                              color: Colors.grey.shade600,
                              fontSize: 11,
                            ),
                          ),
                        ],
                      ),
                    ),
                    Text(
                      _score(member['execution_score']),
                      style: const TextStyle(
                        color: navy,
                        fontWeight: FontWeight.bold,
                        fontSize: 17,
                      ),
                    ),
                  ],
                ),
                const Divider(height: 24),
                _detailRow('Email', member['email']),
                _detailRow('Completed Tasks', member['completed_tasks']),
                _detailRow('Total Tasks', member['task_count']),
                _detailRow(
                  'Completion Score',
                  _score(member['completion_score']),
                ),
                _detailRow('Quality Score', _score(member['quality_score'])),
                _detailRow('Deadline Score', _score(member['deadline_score'])),
                _detailRow('Progress Score', _score(member['progress_score'])),
                _detailRow(
                  'Data Completeness',
                  _score(member['data_completeness']),
                ),
                if (tasks.isNotEmpty) ...[
                  const SizedBox(height: 12),
                  const Text(
                    'Assigned Tasks',
                    style: TextStyle(color: navy, fontWeight: FontWeight.bold),
                  ),
                  const SizedBox(height: 6),
                  ...tasks.map((taskItem) {
                    final task = _map(taskItem);
                    return ListTile(
                      contentPadding: EdgeInsets.zero,
                      dense: true,
                      leading: const Icon(Icons.task_alt, color: Colors.green),
                      title: Text(_text(task['title'])),
                      subtitle: Text(
                        'Status: ${_text(task['status'])} · '
                        'Progress: ${_text(task['progress'], '0')}%',
                      ),
                    );
                  }),
                ],
              ],
            ),
          ),
        );
      }).toList(),
    );
  }

  Widget _buildMonitoring() {
    final monitoring = _map(_data['risk_and_monitoring']);
    final latest = _map(monitoring['latest_monitoring_update']);

    return _detailCard([
      _detailRow('Monitoring Updates', monitoring['monitoring_update_count']),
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
      _detailRow('Notes', latest['notes']),
      const Divider(height: 24),
      const Align(
        alignment: Alignment.centerLeft,
        child: Text(
          'Risk Prediction Information',
          style: TextStyle(color: navy, fontWeight: FontWeight.bold),
        ),
      ),
      const SizedBox(height: 8),
      Text(
        _text(monitoring['risk_prediction_note']),
        style: TextStyle(color: Colors.grey.shade700),
      ),
    ]);
  }

  Widget _buildRecommendations() {
    final recommendations = _list(_data['recommendations']);

    if (recommendations.isEmpty) {
      return const Card(
        child: Padding(
          padding: EdgeInsets.all(16),
          child: Text('No recommendations recorded.'),
        ),
      );
    }

    return Card(
      child: Column(
        children: recommendations.map((item) {
          return ListTile(
            leading: const Icon(Icons.lightbulb_outline, color: Colors.orange),
            title: Text(item.toString()),
          );
        }).toList(),
      ),
    );
  }

  // ==================================================
  // MAIN BUILD
  // ==================================================

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: background,
      appBar: AppBar(
        backgroundColor: navy,
        foregroundColor: Colors.white,
        title: const Text(
          'Achievement Report',
          style: TextStyle(fontWeight: FontWeight.bold),
        ),
        actions: [
          IconButton(
            tooltip: 'Refresh Report',
            onPressed: _loading ? null : _loadReport,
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
                    const Icon(
                      Icons.error_outline,
                      color: Colors.red,
                      size: 45,
                    ),
                    const SizedBox(height: 12),
                    const Text(
                      'Unable to load achievement report',
                      style: TextStyle(fontWeight: FontWeight.bold),
                    ),
                    const SizedBox(height: 8),
                    Text(_error!, textAlign: TextAlign.center),
                    const SizedBox(height: 14),
                    ElevatedButton(
                      onPressed: _loadReport,
                      child: const Text('Try Again'),
                    ),
                  ],
                ),
              ),
            )
          : Column(
              children: [
                Expanded(
                  child: RefreshIndicator(
                    onRefresh: _loadReport,
                    child: ListView(
                      physics: const AlwaysScrollableScrollPhysics(),
                      padding: const EdgeInsets.all(16),
                      children: [
                        _sectionTitle('Project Overview', Icons.info_outline),
                        _buildProjectOverview(),
                        _sectionTitle(
                          'Overall Evaluation',
                          Icons.assessment_outlined,
                        ),
                        _buildEvaluation(),
                        _sectionTitle('Team Execution', Icons.groups_outlined),
                        _buildTeamExecution(),
                        _sectionTitle(
                          'Task Summary and Achievements',
                          Icons.task_alt,
                        ),
                        _buildTaskSummary(),
                        _sectionTitle(
                          'Individual Contributions',
                          Icons.people_outline,
                        ),
                        _buildContributions(),
                        _sectionTitle(
                          'Risk and Monitoring',
                          Icons.monitor_heart_outlined,
                        ),
                        _buildMonitoring(),
                        _sectionTitle(
                          'Recommendations',
                          Icons.lightbulb_outline,
                        ),
                        _buildRecommendations(),
                        _sectionTitle('Completion Notes', Icons.notes),
                        _detailCard([
                          Align(
                            alignment: Alignment.centerLeft,
                            child: Text(
                              _text(
                                _data['completion_notes'],
                                'No completion notes recorded.',
                              ),
                            ),
                          ),
                        ]),
                        const SizedBox(height: 24),
                        const Center(
                          child: Text(
                            'DEPT OF CSE[AI&ML], DR TTIT KGF',
                            style: TextStyle(
                              color: navy,
                              fontWeight: FontWeight.bold,
                              fontSize: 12,
                            ),
                          ),
                        ),
                        const SizedBox(height: 20),
                      ],
                    ),
                  ),
                ),
                SafeArea(
                  top: false,
                  child: Container(
                    padding: const EdgeInsets.all(12),
                    decoration: const BoxDecoration(
                      color: Colors.white,
                      boxShadow: [
                        BoxShadow(
                          color: Colors.black12,
                          blurRadius: 6,
                          offset: Offset(0, -2),
                        ),
                      ],
                    ),
                    child: Row(
                      children: [
                        Expanded(
                          child: OutlinedButton.icon(
                            onPressed: _pdfLoading ? null : _printPdf,
                            icon: const Icon(Icons.print_outlined),
                            label: const Text('Save / print PDF'),
                          ),
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: ElevatedButton.icon(
                            onPressed: _pdfLoading ? null : _sharePdf,
                            icon: _pdfLoading
                                ? const SizedBox(
                                    width: 17,
                                    height: 17,
                                    child: CircularProgressIndicator(
                                      strokeWidth: 2,
                                      color: Colors.white,
                                    ),
                                  )
                                : const Icon(Icons.picture_as_pdf),
                            label: Text(
                              _pdfLoading ? 'Preparing...' : 'Share PDF',
                            ),
                            style: ElevatedButton.styleFrom(
                              backgroundColor: navy,
                              foregroundColor: Colors.white,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ],
            ),
    );
  }
}
