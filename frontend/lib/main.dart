
import 'package:cupertino_ui/cupertino_ui.dart';
import 'package:flutter/foundation.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_localizations/flutter_localizations.dart'
    as flutter_l10n;
import 'package:fl_chart/fl_chart.dart';

import 'project_form_screen.dart';
import 'projects_screen.dart';
import 'auth_gate.dart';
import 'api_config.dart';

void main() {
  if (kReleaseMode && !ApiConfig.hasProductionUrl) {
    runApp(const _ReleaseConfigurationRequiredApp());
    return;
  }

  runApp(const ProjectShieldApp());
}

class _ReleaseConfigurationRequiredApp extends StatelessWidget {
  const _ReleaseConfigurationRequiredApp();

  @override
  Widget build(BuildContext context) {
    return const MaterialApp(
      home: Scaffold(
        body: Center(
          child: Padding(
            padding: EdgeInsets.all(24),
            child: Text(
              'ProjectShield requires an HTTPS production API URL. '
              'Build with --dart-define=API_BASE_URL=https://your-api-host.',
              textAlign: TextAlign.center,
            ),
          ),
        ),
      ),
    );
  }
}

// ============================================================
// PROJECTSHIELD THEME
// ============================================================

const navy = Color(0xFF14243A);
const background = Color(0xFFF5F6F3);
const muted = Color(0xFF778393);
const blue = Color(0xFF4169A8);
const orange = Color(0xFFD58A35);
const green = Color(0xFF39836B);
const red = Color(0xFFC75D57);

// ============================================================
// APPLICATION
// ============================================================

class ProjectShieldApp extends StatelessWidget {
  const ProjectShieldApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      debugShowCheckedModeBanner: false,
      title: 'ProjectShield',
      theme: ThemeData(
        useMaterial3: true,
        scaffoldBackgroundColor: background,
        fontFamily: 'Roboto',
        colorScheme: ColorScheme.fromSeed(
          seedColor: navy,
          primary: navy,
        ),
      ),
      localizationsDelegates: const [
        GlobalMaterialLocalizations.delegate,
        flutter_l10n.GlobalWidgetsLocalizations.delegate,
        GlobalCupertinoLocalizations.delegate,
      ],
      supportedLocales: const [
        Locale('en'),
      ],
      home: const AuthGate(),
    );
  }
}

// ============================================================
// DASHBOARD
// ============================================================

class Dashboard extends StatefulWidget {
  final Map<String, dynamic> user;
  final VoidCallback onLogout;

  const Dashboard({
    super.key,
    required this.user,
    required this.onLogout,
  });

  @override
  State<Dashboard> createState() => _DashboardState();
}

class _DashboardState extends State<Dashboard> {
  final Map<String, int> _riskCounts = {
    'low': 0,
    'medium': 0,
    'high': 0,
  };

  Map<String, dynamic>? _latestProjectData;
  String? _latestRisk;
  bool _showHistoricalInsights = false;

  int get _totalPredictions =>
      _riskCounts.values.fold(0, (sum, value) => sum + value);

  double _riskPercentage(String risk) {
    if (_totalPredictions == 0) {
      const baseline = {
        'low': 69.24,
        'medium': 27.74,
        'high': 3.02,
      };

      return baseline[risk]!;
    }

    return (_riskCounts[risk]! / _totalPredictions) * 100;
  }

  void _recordPrediction(Map<String, dynamic> outcome) {
    final result = Map<String, dynamic>.from(
      outcome['result'] as Map,
    );

    final projectData = Map<String, dynamic>.from(
      outcome['project_data'] as Map,
    );

    final risk = result['predicted_risk']
        ?.toString()
        .toLowerCase();

    if (risk == null || !_riskCounts.containsKey(risk)) {
      return;
    }

    setState(() {
      _riskCounts[risk] = _riskCounts[risk]! + 1;
      _latestRisk = risk;
      _latestProjectData = projectData;
    });
  }

  Future<void> _openProjectForm() async {
    final outcome = await Navigator.push<Map<String, dynamic>>(
      context,
      MaterialPageRoute(
        builder: (context) => const ProjectFormScreen(),
      ),
    );

    if (!mounted || outcome == null) return;

    _recordPrediction(outcome);
  }

  // ==========================================================
  // OPEN MY PROJECTS
  // ==========================================================

  void _openMyProjects() {
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (context) => const ProjectsScreen(),
      ),
    );
  }

  Color _latestRiskColor() {
    switch (_latestRisk) {
      case 'high':
        return const Color(0xFFFF8A80);
      case 'medium':
        return const Color(0xFFFFC477);
      case 'low':
        return const Color(0xFF80D6B5);
      default:
        return Colors.white70;
    }
  }

  String _latestRiskHeading() {
    switch (_latestRisk) {
      case 'high':
        return 'High risk detected';
      case 'medium':
        return 'Moderate risk detected';
      case 'low':
        return 'Low risk detected';
      default:
        return 'No project analysed yet';
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: background,
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(20, 14, 20, 30),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // ==================================================
              // BRAND HEADER
              // ==================================================

              Row(
                children: [
                  Image.asset(
                    'assets/projectshield_mark.png',
                    width: 43,
                    height: 43,
                    fit: BoxFit.contain,
                  ),
                  const SizedBox(width: 11),
                  const Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'PROJECTSHIELD',
                        style: TextStyle(
                          color: navy,
                          fontSize: 17,
                          fontWeight: FontWeight.w900,
                          letterSpacing: 1.1,
                        ),
                      ),
                      Text(
                        'PROJECT INTELLIGENCE SYSTEM',
                        style: TextStyle(
                          color: muted,
                          fontSize: 9,
                          letterSpacing: 1.2,
                        ),
                      ),
                    ],
                  ),
                  const Spacer(),

                  // USER PROFILE AND LOGOUT

                  PopupMenuButton<String>(
                    icon: const Icon(
                      Icons.account_circle_outlined,
                      size: 29,
                      color: navy,
                    ),
                    onSelected: (value) {
                      if (value == 'logout') {
                        _confirmLogout();
                      }
                    },
                    itemBuilder: (context) => [
                      PopupMenuItem<String>(
                        enabled: false,
                        child: SizedBox(
                          width: 170,
                          child: Text(
                            widget.user['full_name']?.toString() ??
                                'User',
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              color: navy,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                        ),
                      ),
                      const PopupMenuItem<String>(
                        enabled: false,
                        child: Text(
                          'ProjectShield account',
                          style: TextStyle(
                            color: muted,
                            fontSize: 11,
                          ),
                        ),
                      ),
                      const PopupMenuDivider(),
                      const PopupMenuItem<String>(
                        value: 'logout',
                        child: Row(
                          children: [
                            Icon(
                              Icons.logout,
                              size: 19,
                              color: red,
                            ),
                            SizedBox(width: 10),
                            Text('Logout'),
                          ],
                        ),
                      ),
                    ],
                  ),
                ],
              ),

              const SizedBox(height: 32),

              // ==================================================
              // OVERVIEW
              // ==================================================

              const Text(
                'OVERVIEW',
                style: TextStyle(
                  color: blue,
                  fontWeight: FontWeight.bold,
                  fontSize: 11,
                  letterSpacing: 2,
                ),
              ),

              const SizedBox(height: 7),

              const Text(
                'Project control centre',
                style: TextStyle(
                  color: navy,
                  fontSize: 25,
                  fontWeight: FontWeight.w800,
                  letterSpacing: -0.7,
                ),
              ),

              const SizedBox(height: 5),

              Text(
                'Welcome, ${widget.user['full_name'] ?? 'User'}. '
                'Understand risks. Stay ahead of failure.',
                style: const TextStyle(
                  color: muted,
                  fontSize: 13,
                ),
              ),

              const SizedBox(height: 25),

              // ==================================================
              // ANALYSE PROJECT BUTTON
              // ==================================================

              SizedBox(
                width: double.infinity,
                child: ElevatedButton.icon(
                  onPressed: _openProjectForm,
                  icon: const Icon(Icons.analytics_outlined),
                  label: const Text('Analyse a Project'),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: navy,
                    foregroundColor: Colors.white,
                    padding: const EdgeInsets.symmetric(vertical: 16),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12),
                    ),
                  ),
                ),
              ),

              const SizedBox(height: 12),

              // ==================================================
              // MY PROJECTS BUTTON
              // ==================================================

              SizedBox(
                width: double.infinity,
                child: OutlinedButton.icon(
                  onPressed: _openMyProjects,
                  icon: const Icon(Icons.folder_copy_outlined),
                  label: const Text('My Projects'),
                  style: OutlinedButton.styleFrom(
                    foregroundColor: navy,
                    side: const BorderSide(color: navy),
                    padding: const EdgeInsets.symmetric(vertical: 16),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12),
                    ),
                  ),
                ),
              ),

              const SizedBox(height: 25),

              // ==================================================
              // PROJECT HEALTH PANEL
              // ==================================================

              Container(
                width: double.infinity,
                padding: const EdgeInsets.all(21),
                decoration: BoxDecoration(
                  color: navy,
                  borderRadius: BorderRadius.circular(19),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        const Text(
                          'PROJECT HEALTH',
                          style: TextStyle(
                            color: Colors.white60,
                            fontSize: 10,
                            letterSpacing: 1.7,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                        const Spacer(),
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 11,
                            vertical: 6,
                          ),
                          decoration: BoxDecoration(
                            color: _latestRiskColor().withValues(
                              alpha: 0.18,
                            ),
                            borderRadius: BorderRadius.circular(20),
                          ),
                          child: Text(
                            _latestRisk?.toUpperCase() ?? 'NOT ANALYSED',
                            style: TextStyle(
                              color: _latestRiskColor(),
                              fontSize: 10,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                        ),
                      ],
                    ),

                    const SizedBox(height: 24),

                    Text(
                      _latestRiskHeading(),
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 22,
                        fontWeight: FontWeight.bold,
                      ),
                    ),

                    const SizedBox(height: 8),

                    Text(
                      _latestRisk == null
                          ? 'Submit a project to see its individual ML risk assessment.'
                          : 'Latest ML prediction: ${_latestRisk!.toUpperCase()} risk. Review the project details and recommendations.',
                      style: const TextStyle(
                        color: Colors.white70,
                        height: 1.5,
                        fontSize: 13,
                      ),
                    ),

                    const SizedBox(height: 23),

                    Container(height: 1, color: Colors.white24),

                    const SizedBox(height: 16),

                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        const _HeroMetric(
                          value: '03',
                          label: 'Risk levels',
                        ),
                        _HeroMetric(
                          value: '$_totalPredictions',
                          label: 'Analysed projects',
                        ),
                        const _HeroMetric(
                          value: 'ML',
                          label: 'Prediction engine',
                        ),
                      ],
                    ),
                  ],
                ),
              ),

              // ==================================================
              // LATEST PROJECT SNAPSHOT
              // ==================================================

              if (_latestProjectData != null) ...[
                const SizedBox(height: 28),

                const _SectionHeading(
                  title: 'Latest project snapshot',
                  subtitle: 'Details from the most recently analysed project',
                ),

                const SizedBox(height: 15),

                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.all(19),
                  decoration: _panelStyle(),
                  child: Column(
                    children: [
                      _RiskRow(
                        color: blue,
                        title: 'Planned budget',
                        value:
                            '${_latestProjectData!['planned_budget_uah']} UAH',
                      ),
                      const SizedBox(height: 15),
                      _RiskRow(
                        color: orange,
                        title: 'Planned duration',
                        value:
                            '${_latestProjectData!['planned_duration_months']} months',
                      ),
                      const SizedBox(height: 15),
                      _RiskRow(
                        color: green,
                        title: 'Team size',
                        value: '${_latestProjectData!['team_size']} members',
                      ),
                      const SizedBox(height: 15),
                      _RiskRow(
                        color: red,
                        title: 'Team workload',
                        value:
                            '${_latestProjectData!['resource_utilization_pct']}%',
                      ),
                    ],
                  ),
                ),
              ],

              const SizedBox(height: 28),

              // ==================================================
              // RISK DISTRIBUTION
              // ==================================================

              const _SectionHeading(
                title: 'Risk assessment',
                subtitle: 'Project risk classification',
              ),

              const SizedBox(height: 15),

              Container(
                padding: const EdgeInsets.all(19),
                decoration: _panelStyle(),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        const Text(
                          'Risk distribution',
                          style: TextStyle(
                            color: navy,
                            fontWeight: FontWeight.bold,
                            fontSize: 15,
                          ),
                        ),
                        const Spacer(),
                        Text(
                          _totalPredictions == 0
                              ? 'DATASET BASELINE'
                              : 'LIVE SESSION',
                          style: const TextStyle(
                            color: muted,
                            fontSize: 9,
                            letterSpacing: 1,
                          ),
                        ),
                      ],
                    ),

                    const SizedBox(height: 20),

                    SizedBox(
                      height: 190,
                      child: PieChart(
                        PieChartData(
                          sectionsSpace: 3,
                          centerSpaceRadius: 48,
                          sections: [
                            PieChartSectionData(
                              value: _riskPercentage('low'),
                              color: green,
                              title:
                                  '${_riskPercentage('low').toStringAsFixed(1)}%',
                              radius: 55,
                              titleStyle: const TextStyle(
                                color: Colors.white,
                                fontSize: 10,
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                            PieChartSectionData(
                              value: _riskPercentage('medium'),
                              color: orange,
                              title:
                                  '${_riskPercentage('medium').toStringAsFixed(1)}%',
                              radius: 55,
                              titleStyle: const TextStyle(
                                color: Colors.white,
                                fontSize: 10,
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                            PieChartSectionData(
                              value: _riskPercentage('high'),
                              color: red,
                              title: '',
                              radius: 55,
                            ),
                          ],
                        ),
                      ),
                    ),

                    const SizedBox(height: 21),

                    _RiskRow(
                      color: green,
                      title: 'Low risk',
                      value:
                          '${_riskPercentage('low').toStringAsFixed(2)}%',
                    ),

                    const SizedBox(height: 13),

                    _RiskRow(
                      color: orange,
                      title: 'Medium risk',
                      value:
                          '${_riskPercentage('medium').toStringAsFixed(2)}%',
                    ),

                    const SizedBox(height: 13),

                    _RiskRow(
                      color: red,
                      title: 'High risk',
                      value:
                          '${_riskPercentage('high').toStringAsFixed(2)}%',
                    ),

                    const SizedBox(height: 12),

                    Text(
                      _totalPredictions == 0
                          ? 'Showing the original dataset distribution. Live predictions will replace these values during this app session.'
                          : 'Distribution is calculated from $_totalPredictions project predictions in the current app session.',
                      style: const TextStyle(
                        color: muted,
                        fontSize: 11,
                        height: 1.5,
                      ),
                    ),
                  ],
                ),
              ),

              Card(
                margin: EdgeInsets.zero,
                child: ListTile(
                  title: const Text(
                    'Historical risk insights',
                    style: TextStyle(
                      color: navy,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  subtitle: const Text(
                    'Dataset averages, not measurements from this project.',
                  ),
                  trailing: Icon(
                    _showHistoricalInsights
                        ? Icons.expand_less
                        : Icons.expand_more,
                    color: navy,
                  ),
                  onTap: () => setState(
                    () => _showHistoricalInsights = !_showHistoricalInsights,
                  ),
                ),
              ),
              if (_showHistoricalInsights) ...[
                const SizedBox(height: 18),

                // ==================================================
                // BUDGET MONITORING
                // ==================================================

              const _SectionHeading(
                title: 'Budget monitoring',
                subtitle: 'Average budget overrun by risk level',
              ),

              const SizedBox(height: 15),

              Container(
                padding: const EdgeInsets.all(19),
                decoration: _panelStyle(),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Row(
                      children: [
                        Text(
                          'Budget overrun analysis',
                          style: TextStyle(
                            color: navy,
                            fontWeight: FontWeight.bold,
                            fontSize: 15,
                          ),
                        ),
                        Spacer(),
                        Text(
                          'DATASET',
                          style: TextStyle(
                            color: muted,
                            fontSize: 9,
                            letterSpacing: 1,
                          ),
                        ),
                      ],
                    ),

                    const SizedBox(height: 20),

                    SizedBox(
                      height: 220,
                      child: BarChart(
                        BarChartData(
                          maxY: 50,
                          minY: 0,
                          gridData: FlGridData(show: true),
                          borderData: FlBorderData(show: false),
                          titlesData: _chartTitles(
                            interval: 10,
                            suffix: '%',
                          ),
                          barGroups: [
                            _barGroup(0, 29.54, green),
                            _barGroup(1, 39.68, orange),
                            _barGroup(2, 44.30, red),
                          ],
                        ),
                      ),
                    ),

                    const SizedBox(height: 15),

                    const _RiskRow(
                      color: green,
                      title: 'Low risk',
                      value: '29.54%',
                    ),

                    const SizedBox(height: 12),

                    const _RiskRow(
                      color: orange,
                      title: 'Medium risk',
                      value: '39.68%',
                    ),

                    const SizedBox(height: 12),

                    const _RiskRow(
                      color: red,
                      title: 'High risk',
                      value: '44.30%',
                    ),

                    const SizedBox(height: 14),

                    const Text(
                      'Historical dataset averages. These are not actual measurements from the latest project.',
                      style: TextStyle(
                        color: muted,
                        fontSize: 11,
                        height: 1.5,
                      ),
                    ),
                  ],
                ),
              ),

              const SizedBox(height: 28),

              // ==================================================
              // SCHEDULE MONITORING
              // ==================================================

              const _SectionHeading(
                title: 'Schedule monitoring',
                subtitle: 'Average project delay by risk level',
              ),

              const SizedBox(height: 15),

              Container(
                padding: const EdgeInsets.all(19),
                decoration: _panelStyle(),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Row(
                      children: [
                        Text(
                          'Schedule delay analysis',
                          style: TextStyle(
                            color: navy,
                            fontWeight: FontWeight.bold,
                            fontSize: 15,
                          ),
                        ),
                        Spacer(),
                        Text(
                          'DATASET',
                          style: TextStyle(
                            color: muted,
                            fontSize: 9,
                            letterSpacing: 1,
                          ),
                        ),
                      ],
                    ),

                    const SizedBox(height: 20),

                    SizedBox(
                      height: 220,
                      child: BarChart(
                        BarChartData(
                          maxY: 100,
                          minY: 0,
                          gridData: FlGridData(show: true),
                          borderData: FlBorderData(show: false),
                          titlesData: _chartTitles(
                            interval: 20,
                            suffix: '',
                          ),
                          barGroups: [
                            _barGroup(0, 18.40, green),
                            _barGroup(1, 48.22, orange),
                            _barGroup(2, 84.01, red),
                          ],
                        ),
                      ),
                    ),

                    const SizedBox(height: 15),

                    const _RiskRow(
                      color: green,
                      title: 'Low risk',
                      value: '18.40 days',
                    ),

                    const SizedBox(height: 12),

                    const _RiskRow(
                      color: orange,
                      title: 'Medium risk',
                      value: '48.22 days',
                    ),

                    const SizedBox(height: 12),

                    const _RiskRow(
                      color: red,
                      title: 'High risk',
                      value: '84.01 days',
                    ),

                    const SizedBox(height: 14),

                    const Text(
                      'Historical dataset averages. Actual project delays are not collected by the current form.',
                      style: TextStyle(
                        color: muted,
                        fontSize: 11,
                        height: 1.5,
                      ),
                    ),
                  ],
                ),
              ),

              const SizedBox(height: 28),

              // ==================================================
              // QUALITY MONITORING
              // ==================================================

              const _SectionHeading(
                title: 'Quality monitoring',
                subtitle: 'Average quality score by risk level',
              ),

              const SizedBox(height: 15),

              Container(
                padding: const EdgeInsets.all(19),
                decoration: _panelStyle(),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Row(
                      children: [
                        Text(
                          'Quality score analysis',
                          style: TextStyle(
                            color: navy,
                            fontWeight: FontWeight.bold,
                            fontSize: 15,
                          ),
                        ),
                        Spacer(),
                        Text(
                          'DATASET',
                          style: TextStyle(
                            color: muted,
                            fontSize: 9,
                            letterSpacing: 1,
                          ),
                        ),
                      ],
                    ),

                    const SizedBox(height: 20),

                    SizedBox(
                      height: 220,
                      child: BarChart(
                        BarChartData(
                          maxY: 5,
                          minY: 0,
                          gridData: FlGridData(show: true),
                          borderData: FlBorderData(show: false),
                          titlesData: _chartTitles(
                            interval: 1,
                            suffix: '',
                          ),
                          barGroups: [
                            _barGroup(0, 4.57, green),
                            _barGroup(1, 4.22, orange),
                            _barGroup(2, 4.03, red),
                          ],
                        ),
                      ),
                    ),

                    const SizedBox(height: 15),

                    const _RiskRow(
                      color: green,
                      title: 'Low risk',
                      value: '4.57 / 5',
                    ),

                    const SizedBox(height: 12),

                    const _RiskRow(
                      color: orange,
                      title: 'Medium risk',
                      value: '4.22 / 5',
                    ),

                    const SizedBox(height: 12),

                    const _RiskRow(
                      color: red,
                      title: 'High risk',
                      value: '4.03 / 5',
                    ),

                    const SizedBox(height: 14),

                    const Text(
                      'Historical dataset averages. Quality scores are not collected by the current project form.',
                      style: TextStyle(
                        color: muted,
                        fontSize: 11,
                        height: 1.5,
                      ),
                    ),
                  ],
                ),
              ),

              ],
              const SizedBox(height: 28),

              // ==================================================
              // PERFORMANCE MONITORING
              // ==================================================

              const _SectionHeading(
                title: 'Performance monitoring',
                subtitle: 'Key project control parameters',
              ),

              const SizedBox(height: 15),

              Row(
                children: [
                  Expanded(
                    child: _MetricCard(
                      icon: Icons.account_balance_wallet_outlined,
                      title: 'Budget',
                      description: 'Financial tracking',
                      color: blue,
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: _MetricCard(
                      icon: Icons.verified_outlined,
                      title: 'Quality',
                      description: 'Deliverable health',
                      color: green,
                    ),
                  ),
                ],
              ),

              const SizedBox(height: 12),

              Row(
                children: [
                  Expanded(
                    child: _MetricCard(
                      icon: Icons.schedule_outlined,
                      title: 'Schedule',
                      description: 'Delay monitoring',
                      color: orange,
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: _MetricCard(
                      icon: Icons.groups_outlined,
                      title: 'Resources',
                      description: 'Team utilisation',
                      color: red,
                    ),
                  ),
                ],
              ),

              const SizedBox(height: 28),

              // ==================================================
              // RISK INTELLIGENCE
              // ==================================================

              const _SectionHeading(
                title: 'Risk intelligence',
                subtitle: 'Factors that need attention',
              ),

              const SizedBox(height: 15),

              Container(
                decoration: _panelStyle(),
                child: const Column(
                  children: [
                    _SignalRow(
                      icon: Icons.account_tree_outlined,
                      title: 'Project complexity',
                      detail: 'Technical complexity can increase risk',
                      color: orange,
                    ),
                    Divider(
                      height: 1,
                      indent: 17,
                      endIndent: 17,
                    ),
                    _SignalRow(
                      icon: Icons.people_outline,
                      title: 'Team experience',
                      detail: 'Review experience and resource allocation',
                      color: blue,
                    ),
                    Divider(
                      height: 1,
                      indent: 17,
                      endIndent: 17,
                    ),
                    _SignalRow(
                      icon: Icons.track_changes_outlined,
                      title: 'Risk mitigation',
                      detail: 'Review existing mitigation measures',
                      color: red,
                    ),
                  ],
                ),
              ),

              const SizedBox(height: 25),

              // ==================================================
              // FOOTER
              // ==================================================

              Center(
                child: Column(
                  children: [
                    const Text(
                      'PROJECTSHIELD',
                      style: TextStyle(
                        color: navy,
                        fontWeight: FontWeight.bold,
                        letterSpacing: 2,
                        fontSize: 11,
                      ),
                    ),
                    const SizedBox(height: 5),
                    const Text(
                      'Intelligent Project Risk Prediction & Management',
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        color: muted,
                        fontSize: 10,
                      ),
                    ),
                    const SizedBox(height: 5),
                    const Text(
                      'DEPT OF CSE[AI&ML], DR TTIT KGF',
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        color: muted,
                        fontSize: 9,
                        letterSpacing: 0.5,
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

  // ==========================================================
  // LOGOUT CONFIRMATION
  // ==========================================================

  Future<void> _confirmLogout() async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) {
        return AlertDialog(
          title: const Text('Logout'),
          content: const Text(
            'Are you sure you want to log out of ProjectShield?',
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(dialogContext, false),
              child: const Text('Cancel'),
            ),
            ElevatedButton(
              onPressed: () => Navigator.pop(dialogContext, true),
              style: ElevatedButton.styleFrom(
                backgroundColor: navy,
                foregroundColor: Colors.white,
              ),
              child: const Text('Logout'),
            ),
          ],
        );
      },
    );

    if (confirmed == true && mounted) {
      widget.onLogout();
    }
  }
}

// ============================================================
// COMMON CHART TITLES
// ============================================================

FlTitlesData _chartTitles({
  required double interval,
  required String suffix,
}) {
  return FlTitlesData(
    topTitles: const AxisTitles(
      sideTitles: SideTitles(showTitles: false),
    ),
    rightTitles: const AxisTitles(
      sideTitles: SideTitles(showTitles: false),
    ),
    leftTitles: AxisTitles(
      sideTitles: SideTitles(
        showTitles: true,
        reservedSize: 38,
        interval: interval,
        getTitlesWidget: (value, meta) {
          return Text(
            '${value.toInt()}$suffix',
            style: const TextStyle(
              color: muted,
              fontSize: 10,
            ),
          );
        },
      ),
    ),
    bottomTitles: AxisTitles(
      sideTitles: SideTitles(
        showTitles: true,
        reservedSize: 35,
        getTitlesWidget: (value, meta) {
          const labels = ['Low', 'Medium', 'High'];
          final index = value.toInt();

          if (index < 0 || index >= labels.length) {
            return const SizedBox.shrink();
          }

          return SideTitleWidget(
            meta: meta,
            child: Text(
              labels[index],
              style: const TextStyle(
                color: navy,
                fontSize: 11,
                fontWeight: FontWeight.w500,
              ),
            ),
          );
        },
      ),
    ),
  );
}

// ============================================================
// COMMON BAR GROUP
// ============================================================

BarChartGroupData _barGroup(
  int x,
  double value,
  Color color,
) {
  return BarChartGroupData(
    x: x,
    barRods: [
      BarChartRodData(
        toY: value,
        color: color,
        width: 30,
        borderRadius: BorderRadius.circular(5),
      ),
    ],
  );
}

// ============================================================
// PANEL STYLE
// ============================================================

BoxDecoration _panelStyle() {
  return BoxDecoration(
    color: Colors.white,
    borderRadius: BorderRadius.circular(16),
    border: Border.all(
      color: const Color(0xFFE8EBEF),
    ),
  );
}

// ============================================================
// HERO METRIC
// ============================================================

class _HeroMetric extends StatelessWidget {
  final String value;
  final String label;

  const _HeroMetric({
    required this.value,
    required this.label,
  });

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          value,
          style: const TextStyle(
            color: Colors.white,
            fontSize: 22,
            fontWeight: FontWeight.bold,
          ),
        ),
        const SizedBox(height: 4),
        Text(
          label,
          style: const TextStyle(
            color: Colors.white60,
            fontSize: 10,
          ),
        ),
      ],
    );
  }
}

// ============================================================
// SECTION HEADING
// ============================================================

class _SectionHeading extends StatelessWidget {
  final String title;
  final String subtitle;

  const _SectionHeading({
    required this.title,
    required this.subtitle,
  });

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          title,
          style: const TextStyle(
            color: navy,
            fontSize: 18,
            fontWeight: FontWeight.bold,
          ),
        ),
        const SizedBox(height: 4),
        Text(
          subtitle,
          style: const TextStyle(
            color: muted,
            fontSize: 12,
          ),
        ),
      ],
    );
  }
}

// ============================================================
// RISK ROW
// ============================================================

class _RiskRow extends StatelessWidget {
  final Color color;
  final String title;
  final String value;

  const _RiskRow({
    required this.color,
    required this.title,
    required this.value,
  });

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Container(
          width: 9,
          height: 9,
          decoration: BoxDecoration(
            color: color,
            shape: BoxShape.circle,
          ),
        ),
        const SizedBox(width: 11),
        Expanded(
          child: Text(
            title,
            style: const TextStyle(
              color: navy,
              fontSize: 13,
            ),
          ),
        ),
        Text(
          value,
          style: const TextStyle(
            color: navy,
            fontSize: 13,
            fontWeight: FontWeight.bold,
          ),
        ),
      ],
    );
  }
}

// ============================================================
// METRIC CARD
// ============================================================

class _MetricCard extends StatelessWidget {
  final IconData icon;
  final String title;
  final String description;
  final Color color;

  const _MetricCard({
    required this.icon,
    required this.title,
    required this.description,
    required this.color,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(15),
      decoration: _panelStyle(),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, color: color, size: 25),
          const SizedBox(height: 15),
          Text(
            title,
            style: const TextStyle(
              color: navy,
              fontSize: 15,
              fontWeight: FontWeight.bold,
            ),
          ),
          const SizedBox(height: 5),
          Text(
            description,
            style: const TextStyle(
              color: muted,
              fontSize: 10,
            ),
          ),
        ],
      ),
    );
  }
}

// ============================================================
// RISK SIGNAL ROW
// ============================================================

class _SignalRow extends StatelessWidget {
  final IconData icon;
  final String title;
  final String detail;
  final Color color;

  const _SignalRow({
    required this.icon,
    required this.title,
    required this.detail,
    required this.color,
  });

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.all(16),
      child: Row(
        children: [
          Icon(icon, color: color, size: 23),
          const SizedBox(width: 13),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: const TextStyle(
                    color: navy,
                    fontWeight: FontWeight.bold,
                    fontSize: 13,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  detail,
                  style: const TextStyle(
                    color: muted,
                    fontSize: 11,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
