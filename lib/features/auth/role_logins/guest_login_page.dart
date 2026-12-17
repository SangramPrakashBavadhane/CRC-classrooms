import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../core/session_provider.dart';
import '../../../services/auth_service.dart';
import '../../home/app_shell.dart';

class GuestLoginPage extends ConsumerStatefulWidget {
  const GuestLoginPage({super.key});

  @override
  ConsumerState<GuestLoginPage> createState() => _GuestLoginPageState();
}

class _GuestLoginPageState extends ConsumerState<GuestLoginPage> {
  final _nameCtrl = TextEditingController();
  bool _loading = false;
  String? _error;

  @override
  void dispose() {
    _nameCtrl.dispose();
    super.dispose();
  }

  Future<void> _enterAsGuest() async {
    setState(() {
      _loading = true;
      _error = null;
    });

    try {
      final data = await AuthService().loginWithRole(
        role: 'GUEST',
        name: _nameCtrl.text,
      );
      ref.read(sessionProvider.notifier).setFromLogin(data);
      if (!mounted) return;
      Navigator.pushAndRemoveUntil(
        context,
        MaterialPageRoute(builder: (_) => const AppShell()),
        (_) => false,
      );
    } catch (e) {
      setState(() => _error = e.toString().replaceFirst('Exception: ', ''));
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Guest Access')),
      body: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 400),
          child: ListView(
            shrinkWrap: true,
            padding: const EdgeInsets.all(24),
            children: [
              TextField(
                controller: _nameCtrl,
                decoration: const InputDecoration(
                  labelText: 'Your Name (optional)',
                  border: OutlineInputBorder(),
                ),
              ),
              if (_error != null) ...[
                const SizedBox(height: 12),
                Text(_error!, style: const TextStyle(color: Colors.red)),
              ],
              const SizedBox(height: 18),
              FilledButton(
                onPressed: _loading ? null : _enterAsGuest,
                child: Text(_loading ? 'Loading...' : 'Continue as Guest'),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
