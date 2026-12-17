import 'package:flutter/material.dart';
import '../../core/app_theme.dart';
import 'role_logins/admin_login_page.dart';
import 'role_logins/cr_login_page.dart';
import 'role_logins/guest_login_page.dart';
import 'role_logins/professor_login_page.dart';
import 'role_logins/student_login_page.dart';

/// App entry screen: lets user choose their login type (5 separate files).
class LoginPage extends StatelessWidget {
  const LoginPage({super.key});

  @override
  Widget build(BuildContext context) {
    final options = <(String label, IconData icon, WidgetBuilder page)>[
      ('Student', Icons.school_outlined, (_) => const StudentLoginPage()),
      ('Professor', Icons.person_pin_outlined, (_) => const ProfessorLoginPage()),
      ('Admin', Icons.admin_panel_settings_outlined, (_) => const AdminLoginPage()),
      ('CR', Icons.badge_outlined, (_) => const CrLoginPage()),
      ('Guest', Icons.public_outlined, (_) => const GuestLoginPage()),
    ];

    return Scaffold(
      appBar: AppBar(title: const Text('CRC Smart Classroom — Login')),
      body: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 420),
          child: ListView(
            shrinkWrap: true,
            padding: const EdgeInsets.all(24),
            children: [
              const Icon(
                Icons.meeting_room_rounded,
                size: 52,
                color: AppTheme.primaryNavy,
              ),
              const SizedBox(height: 12),
              Text(
                'Welcome to CRC',
                style: Theme.of(context).textTheme.headlineSmall,
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: 4),
              Text(
                'Select how you want to continue',
                style: TextStyle(color: Colors.grey.shade700),
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: 24),
              for (final item in options) ...[
                FilledButton.icon(
                  onPressed: () {
                    Navigator.push(
                      context,
                      MaterialPageRoute(builder: item.$3),
                    );
                  },
                  icon: Icon(item.$2),
                  label: Text(item.$1),
                ),
                const SizedBox(height: 10),
              ],
            ],
          ),
        ),
      ),
    );
  }
}
