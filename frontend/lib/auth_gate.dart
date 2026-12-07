
import 'package:material_ui/material_ui.dart';

import 'auth_service.dart';
import 'login_screen.dart';
import 'main.dart';

class AuthGate extends StatefulWidget {
  const AuthGate({super.key});

  @override
  State<AuthGate> createState() => _AuthGateState();
}

class _AuthGateState extends State<AuthGate> {
  Map<String, dynamic>? _user;
  bool _loading = true;
  String? _error;

  @override
  void initState() {
    super.initState();
    _restoreSession();
  }

  Future<void> _restoreSession() async {
    if (mounted) {
      setState(() {
        _loading = true;
        _error = null;
      });
    }

    try {
      final user = await AuthService.restoreSession();

      if (!mounted) return;

      setState(() {
        _user = user;
        _loading = false;
      });
    } catch (e) {
      if (!mounted) return;

      setState(() {
        _error = 'Unable to connect to the server. '
            'Please check that the ProjectShield backend is running.';
        _loading = false;
      });
    }
  }

  void _handleLogin(Map<String, dynamic> user) {
    setState(() {
      _user = user;
      _error = null;
    });
  }

  Future<void> _handleLogout() async {
    await AuthService.logout();

    if (!mounted) return;

    setState(() {
      _user = null;
    });
  }

  @override
  Widget build(BuildContext context) {
    if (_loading) {
      return const Scaffold(
        backgroundColor: Color(0xFFF5F6F3),
        body: Center(
          child: CircularProgressIndicator(
            color: Color(0xFF14243A),
          ),
        ),
      );
    }

    if (_error != null) {
      return Scaffold(
        backgroundColor: const Color(0xFFF5F6F3),
        body: Center(
          child: Padding(
            padding: const EdgeInsets.all(25),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                const Icon(
                  Icons.cloud_off_outlined,
                  size: 55,
                  color: Color(0xFFC75D57),
                ),
                const SizedBox(height: 18),
                const Text(
                  'Connection unavailable',
                  style: TextStyle(
                    fontSize: 21,
                    fontWeight: FontWeight.bold,
                    color: Color(0xFF14243A),
                  ),
                ),
                const SizedBox(height: 10),
                Text(
                  _error!,
                  textAlign: TextAlign.center,
                  style: const TextStyle(
                    color: Color(0xFF778393),
                    height: 1.5,
                  ),
                ),
                const SizedBox(height: 22),
                ElevatedButton(
                  onPressed: _restoreSession,
                  style: ElevatedButton.styleFrom(
                    backgroundColor: const Color(0xFF14243A),
                    foregroundColor: Colors.white,
                  ),
                  child: const Text('Retry connection'),
                ),
              ],
            ),
          ),
        ),
      );
    }

    if (_user == null) {
      return LoginScreen(onLogin: _handleLogin);
    }

    return Dashboard(
      user: _user!,
      onLogout: _handleLogout,
    );
  }
}
