import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../core/app_theme.dart';
import '../../core/powers.dart';
import '../../core/session_provider.dart';
import '../auth/login_page.dart';
import 'api/profile_update_api.dart';

/// Profile screen styled with the Soft-EdTech Bento design system.
/// Exact same positions & self-service logic (Powers 13 & 14).
class ProfileScreen extends ConsumerWidget {
  const ProfileScreen({super.key});

  Future<void> _openChangeEmailDialog(
    BuildContext context,
    WidgetRef ref,
    SessionState session,
  ) async {
    final controller = TextEditingController(text: session.email);
    String? error;
    bool saving = false;

    await showDialog<void>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDialogState) => AlertDialog(
          title: const Text('Change Email'),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              TextField(
                controller: controller,
                keyboardType: TextInputType.emailAddress,
                decoration: const InputDecoration(
                  labelText: 'New Email Address',
                ),
              ),
              if (error != null) ...[
                const SizedBox(height: 10),
                Text(
                  error!,
                  style: const TextStyle(color: AppTheme.roseIcon, fontSize: 13),
                ),
              ],
            ],
          ),
          actions: [
            TextButton(
              onPressed: saving ? null : () => Navigator.of(ctx).pop(),
              child: const Text('Cancel'),
            ),
            FilledButton(
              onPressed: saving
                  ? null
                  : () async {
                      setDialogState(() {
                        saving = true;
                        error = null;
                      });
                      try {
                        final updated = await ProfileUpdateApi.updateOwnEmail(
                          session: session,
                          newEmail: controller.text,
                        );
                        ref.read(sessionProvider.notifier).updateEmail(updated);
                        if (ctx.mounted) Navigator.of(ctx).pop();
                        if (context.mounted) {
                          ScaffoldMessenger.of(context).showSnackBar(
                            SnackBar(
                              content: Text('Email updated to $updated.'),
                            ),
                          );
                        }
                      } catch (e) {
                        setDialogState(() {
                          saving = false;
                          error = e.toString().replaceFirst('Exception: ', '');
                        });
                      }
                    },
              child: Text(saving ? 'Saving...' : 'Save Email'),
            ),
          ],
        ),
      ),
    );
    controller.dispose();
  }

  Future<void> _openChangeCodeDialog(
    BuildContext context,
    SessionState session,
  ) async {
    final oldCtrl = TextEditingController();
    final newCtrl = TextEditingController();
    String? error;
    bool saving = false;

    await showDialog<void>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDialogState) => AlertDialog(
          title: Text('Change ${session.roleLabel} Access Code'),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              TextField(
                controller: oldCtrl,
                decoration: const InputDecoration(
                  labelText: 'Current Access Code',
                ),
              ),
              const SizedBox(height: 12),
              TextField(
                controller: newCtrl,
                decoration: const InputDecoration(
                  labelText: 'New Access Code',
                ),
              ),
              if (error != null) ...[
                const SizedBox(height: 10),
                Text(
                  error!,
                  style: const TextStyle(color: AppTheme.roseIcon, fontSize: 13),
                ),
              ],
            ],
          ),
          actions: [
            TextButton(
              onPressed: saving ? null : () => Navigator.of(ctx).pop(),
              child: const Text('Cancel'),
            ),
            FilledButton(
              onPressed: saving
                  ? null
                  : () async {
                      setDialogState(() {
                        saving = true;
                        error = null;
                      });
                      try {
                        await ProfileUpdateApi.updateOwnAccessCode(
                          session: session,
                          currentCode: oldCtrl.text,
                          newCode: newCtrl.text,
                        );
                        if (ctx.mounted) Navigator.of(ctx).pop();
                        if (context.mounted) {
                          ScaffoldMessenger.of(context).showSnackBar(
                            SnackBar(
                              content: Text(
                                '${session.roleLabel} access code updated. '
                                'Use your new code next time you log in.',
                              ),
                            ),
                          );
                        }
                      } catch (e) {
                        setDialogState(() {
                          saving = false;
                          error = e.toString().replaceFirst('Exception: ', '');
                        });
                      }
                    },
              child: Text(saving ? 'Saving...' : 'Update Code'),
            ),
          ],
        ),
      ),
    );
    oldCtrl.dispose();
    newCtrl.dispose();
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final session = ref.watch(sessionProvider);
    final isRealUser =
        session.personId.isNotEmpty && session.personId != 'guest';
    final showChangeEmail =
        isRealUser && session.hasPower(AppPowers.changeEmail);
    final showChangeCode = isRealUser &&
        session.hasPower(AppPowers.changeAccessCode) &&
        ProfileUpdateApi.canRoleChangeCode(session);
    final initial = session.displayName.isEmpty
        ? 'U'
        : session.displayName.substring(0, 1).toUpperCase();

    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        // Gradient User Header Card (Blue→Indigo)
        Container(
          padding: const EdgeInsets.all(18),
          decoration: BoxDecoration(
            gradient: AppTheme.blueIndigoGradient,
            borderRadius: BorderRadius.circular(20),
            boxShadow: const [AppTheme.blueGlowShadow],
          ),
          child: Row(
            children: [
              CircleAvatar(
                radius: 28,
                backgroundColor: Colors.white,
                child: Text(
                  initial,
                  style: const TextStyle(
                    fontSize: 22,
                    fontWeight: FontWeight.w700,
                    color: AppTheme.blueIcon,
                  ),
                ),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      session.displayName,
                      style: const TextStyle(
                        fontSize: 18,
                        fontWeight: FontWeight.w700,
                        color: Colors.white,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      session.roleLabel,
                      style: const TextStyle(
                        color: Colors.white70,
                        fontSize: 13,
                        fontWeight: FontWeight.w500,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 12),

        // Details Card
        Card(
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                _InfoRow(
                  icon: Icons.email_outlined,
                  iconBg: AppTheme.blueBg,
                  iconColor: AppTheme.blueIcon,
                  label: 'Email',
                  value: session.email,
                ),
                const SizedBox(height: 10),
                _InfoRow(
                  icon: Icons.phone_outlined,
                  iconBg: AppTheme.emeraldBg,
                  iconColor: AppTheme.emeraldIcon,
                  label: 'Phone',
                  value: session.phone,
                ),
                if (session.sectionLabel != null) ...[
                  const SizedBox(height: 10),
                  _InfoRow(
                    icon: Icons.groups_outlined,
                    iconBg: AppTheme.purpleBg,
                    iconColor: AppTheme.purpleIcon,
                    label: 'Section',
                    value: session.sectionLabel!,
                  ),
                ],
              ],
            ),
          ),
        ),

        if (showChangeEmail || showChangeCode) ...[
          const SizedBox(height: 12),
          Card(
            clipBehavior: Clip.antiAlias,
            child: Column(
              children: [
                if (showChangeEmail)
                  ListTile(
                    leading: Container(
                      width: 38,
                      height: 38,
                      decoration: BoxDecoration(
                        color: AppTheme.blueBg,
                        borderRadius: BorderRadius.circular(11),
                      ),
                      child: const Icon(
                        Icons.alternate_email_rounded,
                        color: AppTheme.blueIcon,
                        size: 20,
                      ),
                    ),
                    title: const Text(
                      'Change Email',
                      style: TextStyle(fontWeight: FontWeight.w600),
                    ),
                    subtitle: const Text(
                      'Update your notification email address',
                      style: TextStyle(fontSize: 12, color: AppTheme.textMuted),
                    ),
                    trailing: const Icon(
                      Icons.chevron_right_rounded,
                      color: AppTheme.textMuted,
                    ),
                    onTap: () => _openChangeEmailDialog(context, ref, session),
                  ),
                if (showChangeEmail && showChangeCode) const Divider(height: 1),
                if (showChangeCode)
                  ListTile(
                    leading: Container(
                      width: 38,
                      height: 38,
                      decoration: BoxDecoration(
                        color: AppTheme.purpleBg,
                        borderRadius: BorderRadius.circular(11),
                      ),
                      child: const Icon(
                        Icons.password_rounded,
                        color: AppTheme.purpleIcon,
                        size: 20,
                      ),
                    ),
                    title: Text(
                      'Change ${session.roleLabel} Access Code',
                      style: const TextStyle(fontWeight: FontWeight.w600),
                    ),
                    subtitle: const Text(
                      'Update your own login code',
                      style: TextStyle(fontSize: 12, color: AppTheme.textMuted),
                    ),
                    trailing: const Icon(
                      Icons.chevron_right_rounded,
                      color: AppTheme.textMuted,
                    ),
                    onTap: () => _openChangeCodeDialog(context, session),
                  ),
              ],
            ),
          ),
        ],

        const SizedBox(height: 12),
        Card(
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'DB Power IDs: ${session.powerIds}',
                  style: const TextStyle(
                    fontWeight: FontWeight.w700,
                    fontSize: 14,
                    color: AppTheme.textPrimary,
                  ),
                ),
                const SizedBox(height: 10),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    for (final power in session.powers)
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 10,
                          vertical: 6,
                        ),
                        decoration: BoxDecoration(
                          color: AppTheme.emeraldBg,
                          borderRadius: BorderRadius.circular(10),
                          border: Border.all(color: AppTheme.emeraldBorder),
                        ),
                        child: Text(
                          AppPowers.labels[power] ?? power,
                          style: const TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w600,
                            color: AppTheme.emeraldIcon,
                          ),
                        ),
                      ),
                  ],
                ),
              ],
            ),
          ),
        ),

        const SizedBox(height: 16),
        // Soft Amber Logout Button (per design guide)
        Container(
          height: 48,
          decoration: BoxDecoration(
            color: const Color(0xFFFFFBEB),
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: AppTheme.amberBorder),
          ),
          child: Material(
            color: Colors.transparent,
            child: InkWell(
              borderRadius: BorderRadius.circular(12),
              onTap: () {
                ref.read(sessionProvider.notifier).clear();
                Navigator.pushAndRemoveUntil(
                  context,
                  MaterialPageRoute(builder: (_) => const LoginPage()),
                  (_) => false,
                );
              },
              child: const Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Icon(Icons.logout_rounded, color: AppTheme.amberIcon, size: 20),
                  SizedBox(width: 8),
                  Text(
                    'Logout',
                    style: TextStyle(
                      color: AppTheme.amberIcon,
                      fontWeight: FontWeight.w700,
                      fontSize: 15,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ],
    );
  }
}

class _InfoRow extends StatelessWidget {
  final IconData icon;
  final Color iconBg;
  final Color iconColor;
  final String label;
  final String value;

  const _InfoRow({
    required this.icon,
    required this.iconBg,
    required this.iconColor,
    required this.label,
    required this.value,
  });

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Container(
          width: 34,
          height: 34,
          decoration: BoxDecoration(
            color: iconBg,
            borderRadius: BorderRadius.circular(10),
          ),
          child: Icon(icon, size: 18, color: iconColor),
        ),
        const SizedBox(width: 10),
        Text(
          '$label: ',
          style: const TextStyle(
            fontWeight: FontWeight.w600,
            color: AppTheme.textPrimary,
          ),
        ),
        Expanded(
          child: Text(
            value,
            style: const TextStyle(color: AppTheme.textSecondary),
          ),
        ),
      ],
    );
  }
}
