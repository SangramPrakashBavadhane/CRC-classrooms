import 'package:flutter/material.dart';
import '../../core/app_theme.dart';
import 'role_logins/admin_login_page.dart';
import 'role_logins/cr_login_page.dart';
import 'role_logins/guest_login_page.dart';
import 'role_logins/professor_login_page.dart';
import 'role_logins/student_login_page.dart';

/// App entry screen styled with the Soft-EdTech Bento design system.
/// Exact same 5 role buttons & navigation logic.
class LoginPage extends StatelessWidget {
  const LoginPage({super.key});

  @override
  Widget build(BuildContext context) {
    final options = <(
      String label,
      String subtitle,
      IconData icon,
      Color iconBg,
      Color iconColor,
      WidgetBuilder page,
    )>[
      (
        'Student',
        'View schedules & available rooms',
        Icons.school_outlined,
        AppTheme.blueBg,
        AppTheme.blueIcon,
        (_) => const StudentLoginPage(),
      ),
      (
        'Professor',
        'Manage lectures & bookings',
        Icons.person_pin_outlined,
        AppTheme.purpleBg,
        AppTheme.purpleIcon,
        (_) => const ProfessorLoginPage(),
      ),
      (
        'Admin',
        'Approvals, overrides & maintenance',
        Icons.admin_panel_settings_outlined,
        AppTheme.roseBg,
        AppTheme.roseIcon,
        (_) => const AdminLoginPage(),
      ),
      (
        'CR',
        'Section timetable & slot requests',
        Icons.badge_outlined,
        AppTheme.emeraldBg,
        AppTheme.emeraldIcon,
        (_) => const CrLoginPage(),
      ),
      (
        'Guest',
        'Quick preview access',
        Icons.public_outlined,
        AppTheme.amberBg,
        AppTheme.amberIcon,
        (_) => const GuestLoginPage(),
      ),
    ];

    return Scaffold(
      backgroundColor: AppTheme.canvasBg,
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 440),
            child: ListView(
              shrinkWrap: true,
              padding: const EdgeInsets.all(24),
              children: [
                // Hero Brand Card
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 20,
                    vertical: 24,
                  ),
                  decoration: BoxDecoration(
                    gradient: AppTheme.heroBannerGradient,
                    borderRadius: BorderRadius.circular(20),
                    border: Border.all(color: AppTheme.borderHero),
                    boxShadow: const [AppTheme.softCardShadow],
                  ),
                  child: Column(
                    children: [
                      Container(
                        width: 58,
                        height: 58,
                        decoration: BoxDecoration(
                          gradient: AppTheme.tealEmeraldGradient,
                          borderRadius: BorderRadius.circular(16),
                          boxShadow: const [AppTheme.tealGlowShadow],
                        ),
                        child: const Icon(
                          Icons.apartment_rounded,
                          size: 30,
                          color: Colors.white,
                        ),
                      ),
                      const SizedBox(height: 14),
                      const Text(
                        'Welcome to CRC',
                        style: TextStyle(
                          fontSize: 24,
                          fontWeight: FontWeight.w700,
                          color: AppTheme.textPrimary,
                        ),
                        textAlign: TextAlign.center,
                      ),
                      const SizedBox(height: 4),
                      const Text(
                        'Classroom Complex, VNIT Nagpur\nSelect how you want to continue',
                        style: TextStyle(
                          fontSize: 13,
                          color: AppTheme.textMuted,
                          height: 1.4,
                        ),
                        textAlign: TextAlign.center,
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 18),

                // Role Cards
                for (final item in options) ...[
                  Container(
                    decoration: BoxDecoration(
                      color: AppTheme.surfaceWhite,
                      borderRadius: BorderRadius.circular(16),
                      border: Border.all(color: AppTheme.borderLight),
                      boxShadow: const [AppTheme.softCardShadow],
                    ),
                    child: Material(
                      color: Colors.transparent,
                      child: InkWell(
                        borderRadius: BorderRadius.circular(16),
                        onTap: () {
                          Navigator.push(
                            context,
                            MaterialPageRoute(builder: item.$6),
                          );
                        },
                        child: Padding(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 14,
                            vertical: 12,
                          ),
                          child: Row(
                            children: [
                              Container(
                                width: 44,
                                height: 44,
                                decoration: BoxDecoration(
                                  color: item.$4,
                                  borderRadius: BorderRadius.circular(12),
                                ),
                                child: Icon(
                                  item.$3,
                                  color: item.$5,
                                  size: 22,
                                ),
                              ),
                              const SizedBox(width: 14),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      item.$1,
                                      style: const TextStyle(
                                        fontSize: 15,
                                        fontWeight: FontWeight.w700,
                                        color: AppTheme.textPrimary,
                                      ),
                                    ),
                                    Text(
                                      item.$2,
                                      style: const TextStyle(
                                        fontSize: 12,
                                        color: AppTheme.textMuted,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                              const Icon(
                                Icons.chevron_right_rounded,
                                color: AppTheme.textHint,
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(height: 10),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }
}
