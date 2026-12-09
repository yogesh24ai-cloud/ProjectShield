import 'package:material_ui/material_ui.dart';

import 'project_form_screen.dart';
import 'projects_screen.dart';

const _bg = Color(0xFF071426);
const _surface = Color(0xFF10243D);
const _blue = Color(0xFF4D9DFF);
const _purple = Color(0xFF9B8CFF);
const _mint = Color(0xFF59D6B5);
const _amber = Color(0xFFFFC36E);
const _white = Color(0xFFF2F6FF);
const _muted = Color(0xFF9BAEC5);

class Dashboard extends StatefulWidget {
  final Map<String, dynamic> user;
  final VoidCallback onLogout;
  const Dashboard({super.key, required this.user, required this.onLogout});

  @override
  State<Dashboard> createState() => _DashboardState();
}

class _DashboardState extends State<Dashboard> {
  final Map<String, int> _counts = {'low': 0, 'medium': 0, 'high': 0};
  String? _latestRisk;
  int _total = 0;

  String get _firstName {
    final name = widget.user['full_name']?.toString().trim() ?? '';
    return name.isEmpty ? 'there' : name.split(RegExp(r'\s+')).first;
  }

  Future<void> _analyse() async {
    final outcome = await Navigator.push<Map<String, dynamic>>(
      context,
      MaterialPageRoute(builder: (_) => const ProjectFormScreen()),
    );
    if (!mounted || outcome == null || outcome['result'] is! Map) return;
    final result = outcome['result'] as Map;
    final risk = result['predicted_risk']?.toString().toLowerCase();
    if (risk == null || !_counts.containsKey(risk)) return;
    setState(() {
      _counts[risk] = _counts[risk]! + 1;
      _latestRisk = risk;
      _total++;
    });
  }

  void _projects() => Navigator.push(
    context,
    MaterialPageRoute(builder: (_) => const ProjectsScreen()),
  );

  Future<void> _logout() async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Sign out of ProjectShield?'),
        content: const Text('Your saved projects and progress will remain in your account.'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Cancel')),
          FilledButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('Sign out')),
        ],
      ),
    );
    if (confirmed == true && mounted) widget.onLogout();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: _bg,
      body: Container(
        decoration: const BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: [Color(0xFF0B1D35), _bg, Color(0xFF101832)],
          ),
        ),
        child: SafeArea(
          child: SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(20, 14, 20, 30),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(children: [
                  Image.asset('assets/projectshield_mark.png', width: 43, height: 43),
                  const SizedBox(width: 11),
                  const Expanded(child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text('PROJECTSHIELD', style: TextStyle(color: _white, fontSize: 16, fontWeight: FontWeight.w900, letterSpacing: 1.2)),
                      SizedBox(height: 3),
                      Text('PROJECT INTELLIGENCE SYSTEM', style: TextStyle(color: _muted, fontSize: 9, letterSpacing: 1.4)),
                    ],
                  )),
                  PopupMenuButton<String>(
                    icon: const CircleAvatar(
                      radius: 19,
                      backgroundColor: Color(0xFF193451),
                      child: Icon(Icons.person_outline, color: _white),
                    ),
                    onSelected: (value) { if (value == 'logout') _logout(); },
                    itemBuilder: (_) => [
                      PopupMenuItem(enabled: false, child: Text(widget.user['full_name']?.toString() ?? 'User')),
                      PopupMenuItem(enabled: false, child: Text(widget.user['email']?.toString() ?? '')),
                      const PopupMenuDivider(),
                      const PopupMenuItem(value: 'logout', child: Text('Sign out')),
                    ],
                  ),
                ]),
                const SizedBox(height: 34),
                const Text('YOUR PROJECT COMMAND CENTRE', style: TextStyle(color: _blue, fontSize: 10, fontWeight: FontWeight.bold, letterSpacing: 2)),
                const SizedBox(height: 10),
                Text('Good to see you, \${_firstName}.', style: const TextStyle(color: _white, fontSize: 27, height: 1.15, fontWeight: FontWeight.w800)),
                const SizedBox(height: 8),
                const Text('Plan clearly. Spot risks early. Deliver with confidence.', style: TextStyle(color: _muted, fontSize: 13, height: 1.5)),
                const SizedBox(height: 25),
                _hero(),
                const SizedBox(height: 16),
                Row(children: [
                  Expanded(child: _action(Icons.folder_copy_outlined, 'My projects', 'Team, tasks and reports', _purple, _projects)),
                  const SizedBox(width: 12),
                  Expanded(child: _action(Icons.shield_outlined, 'Risk analysis', 'Assess a new project', _blue, _analyse)),
                ]),
                const SizedBox(height: 27),
                Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
                  const Text('Risk insights', style: TextStyle(color: _white, fontSize: 18, fontWeight: FontWeight.bold)),
                  Text('\${_total} analyses', style: const TextStyle(color: _muted, fontSize: 11)),
                ]),
                const SizedBox(height: 12),
                _riskPanel(),
                const SizedBox(height: 20),
                _workspace(),
                const SizedBox(height: 26),
                const Center(child: Text('DEPT OF CSE[AI&ML], DR TTIT KGF', style: TextStyle(color: Color(0xFF71859F), fontSize: 9, letterSpacing: 1.1))),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _hero() => Container(
    width: double.infinity,
    padding: const EdgeInsets.all(21),
    decoration: BoxDecoration(
      borderRadius: BorderRadius.circular(22),
      gradient: const LinearGradient(
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
        colors: [Color(0xFF174A7D), Color(0xFF282C68), Color(0xFF342B70)],
      ),
      border: Border.all(color: const Color(0x735D8FD0)),
      boxShadow: const [BoxShadow(color: Color(0x332E7DCE), blurRadius: 25, offset: Offset(0, 12))],
    ),
    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      const Row(children: [
        Icon(Icons.auto_awesome, color: _mint, size: 17),
        SizedBox(width: 8),
        Text('SMART PROJECT MANAGEMENT', style: TextStyle(color: Color(0xFFD7E8FF), fontSize: 9, fontWeight: FontWeight.bold, letterSpacing: 1.4)),
      ]),
      const SizedBox(height: 16),
      const Text('Turn project uncertainty into a clear plan.', style: TextStyle(color: Colors.white, fontSize: 22, height: 1.2, fontWeight: FontWeight.w800)),
      const SizedBox(height: 9),
      const Text('Predict project risks and keep your team, tasks and outcomes on track.', style: TextStyle(color: Color(0xFFD0DDF0), fontSize: 12, height: 1.5)),
      const SizedBox(height: 19),
      SizedBox(width: double.infinity, child: FilledButton.icon(
        onPressed: _analyse,
        icon: const Icon(Icons.bolt, size: 19),
        label: const Text('Analyse a project'),
        style: FilledButton.styleFrom(backgroundColor: _mint, foregroundColor: const Color(0xFF09233B), padding: const EdgeInsets.symmetric(vertical: 14), shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12))),
      )),
    ]),
  );

  Widget _action(IconData icon, String title, String subtitle, Color accent, VoidCallback onTap) => Material(
    color: _surface,
    borderRadius: BorderRadius.circular(17),
    child: InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(17),
      child: Container(
        constraints: const BoxConstraints(minHeight: 126),
        padding: const EdgeInsets.all(15),
        decoration: BoxDecoration(borderRadius: BorderRadius.circular(17), border: Border.all(color: const Color(0xFF29415F))),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Icon(icon, color: accent, size: 24),
          const SizedBox(height: 22),
          Text(title, style: const TextStyle(color: _white, fontWeight: FontWeight.bold, fontSize: 13)),
          const SizedBox(height: 4),
          Text(subtitle, style: const TextStyle(color: _muted, fontSize: 10, height: 1.35)),
        ]),
      ),
    ),
  );

  Widget _riskPanel() {
    final total = _counts.values.fold<int>(0, (sum, value) => sum + value);
    return Container(
      padding: const EdgeInsets.all(17),
      decoration: BoxDecoration(color: _surface, borderRadius: BorderRadius.circular(17), border: Border.all(color: const Color(0xFF29415F))),
      child: Column(children: [
        _riskRow('Low risk', _counts['low']!, _mint, total),
        const SizedBox(height: 15),
        _riskRow('Medium risk', _counts['medium']!, _amber, total),
        const SizedBox(height: 15),
        _riskRow('High risk', _counts['high']!, const Color(0xFFFF7F91), total),
        const SizedBox(height: 14),
        if (_latestRisk == null)
          const Text('Your analysis results will appear here after your first assessment.', style: TextStyle(color: _muted, fontSize: 11, height: 1.4))
        else
          Align(alignment: Alignment.centerLeft, child: Text('Latest result: \${_latestRisk!.toUpperCase()} risk', style: const TextStyle(color: _white, fontSize: 12, fontWeight: FontWeight.w600))),
      ]),
    );
  }

  Widget _riskRow(String label, int count, Color color, int total) {
    final fraction = total == 0 ? 0.0 : count / total;
    return Row(children: [
      SizedBox(width: 86, child: Text(label, style: const TextStyle(color: _muted, fontSize: 11))),
      Expanded(child: ClipRRect(
        borderRadius: BorderRadius.circular(20),
        child: LinearProgressIndicator(value: fraction, minHeight: 7, backgroundColor: const Color(0xFF263B56), valueColor: AlwaysStoppedAnimation<Color>(color)),
      )),
      const SizedBox(width: 11),
      SizedBox(width: 20, child: Text('$count', textAlign: TextAlign.end, style: TextStyle(color: color, fontWeight: FontWeight.bold, fontSize: 12))),
    ]);
  }

  Widget _workspace() => Container(
    padding: const EdgeInsets.all(17),
    decoration: BoxDecoration(color: const Color(0xFF142C49), borderRadius: BorderRadius.circular(17), border: Border.all(color: const Color(0xFF344D70))),
    child: Row(children: [
      Container(width: 42, height: 42, decoration: BoxDecoration(color: _blue.withValues(alpha: 0.14), borderRadius: BorderRadius.circular(13)), child: const Icon(Icons.groups_2_outlined, color: _blue)),
      const SizedBox(width: 13),
      const Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text('Your project workspace', style: TextStyle(color: _white, fontWeight: FontWeight.bold, fontSize: 13)),
        SizedBox(height: 4),
        Text('Manage team tasks, monitor progress and review achievement reports.', style: TextStyle(color: _muted, fontSize: 10, height: 1.4)),
      ])),
      IconButton(tooltip: 'Open projects', onPressed: _projects, icon: const Icon(Icons.arrow_forward_rounded, color: _mint)),
    ]),
  );
}
