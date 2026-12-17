import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../core/session_provider.dart';
import '../../../services/auth_service.dart';
import '../../home/app_shell.dart';

class ProfessorLoginPage extends ConsumerStatefulWidget {
  const ProfessorLoginPage({super.key});

  @override
  ConsumerState<ProfessorLoginPage> createState() => _ProfessorLoginPageState();
}

class _ProfessorLoginPageState extends ConsumerState<ProfessorLoginPage> {
  final _nameCtrl = TextEditingController();
  final _codeCtrl = TextEditingController();
  bool _loading = false;
  String? _error;

  @override
  void dispose() {
    _nameCtrl.dispose();
    _codeCtrl.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (_nameCtrl.text.trim().isEmpty || _codeCtrl.text.trim().isEmpty) {
      setState(() => _error = 'Please enter both name and professor code.');
      return;
    }

    setState(() {
      _loading = true;
      _error = null;
    });

    try {
      final data = await AuthService().loginWithRole(
        role: 'PROFESSOR',
        name: _nameCtrl.text,
        code: _codeCtrl.text,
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
      appBar: AppBar(title: const Text('Professor Login')),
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
                  labelText: 'Full Name (e.g. Dr. S. Kulkarni)',
                  border: OutlineInputBorder(),
                ),
              ),
              const SizedBox(height: 12),
              TextField(
                controller: _codeCtrl,
                decoration: const InputDecoration(
                  labelText: 'Professor Code (e.g. PROF-222)',
                  border: OutlineInputBorder(),
                ),
              ),
              if (_error != null) ...[
                const SizedBox(height: 12),
                Text(_error!, style: const TextStyle(color: Colors.red)),
              ],
              const SizedBox(height: 18),
              FilledButton(
                onPressed: _loading ? null : _submit,
                child: Text(_loading ? 'Checking...' : 'Login & Go to Home'),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
