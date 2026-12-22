import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/app_theme.dart';
import '../../../core/powers.dart';
import '../../../core/session_provider.dart';
import '../../admin_tools/direct_allotment_page.dart';
import '../../admin_tools/master_override_page.dart';
import '../../admin_tools/room_maintenance_page.dart';
import '../../auth/request_position_page.dart';

/// Left slide-out drawer (pure white, vibrant rounded-square icons,
/// Blue→Indigo user profile card). Same 4 items & exact same logic.
class HomeSideDrawer extends ConsumerWidget {
  const HomeSideDrawer({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final session = ref.watch(sessionProvider);
    final initial = session.displayName.isEmpty
        ? 'U'
        : session.displayName.substring(0, 1).toUpperCase();

    final items = [
      if (session.hasPower(AppPowers.requestForPosition))
        (
          title: 'Request for Position',
          subtitle: 'Apply for CR or Professor role',
          icon: Icons.badge_outlined,
          iconColor: Colors.white,
          boxColor: AppTheme.purpleIcon,
          pageBuilder: (BuildContext _) => const RequestPositionPage(),
        ),
      if (session.hasPower(AppPowers.directAllot))
        (
          title: 'Direct Allotment',
          subtitle: 'Allot single or weekly room now',
          icon: Icons.bolt_rounded,
          iconColor: Colors.white,
          boxColor: AppTheme.blueIcon,
          pageBuilder: (BuildContext _) => const DirectAllotmentPage(),
        ),
      if (session.hasPower(AppPowers.masterOverride))
        (
          title: 'Master Override',
          subtitle: 'Block rooms, cancel & notify',
          icon: Icons.block_rounded,
          iconColor: Colors.white,
          boxColor: AppTheme.roseIcon,
          pageBuilder: (BuildContext _) => const MasterOverridePage(),
        ),
      if (session.hasPower(AppPowers.roomMaintenance))
        (
          title: 'Room Maintenance',
          subtitle: 'Active / maintenance toggle',
          icon: Icons.build_outlined,
          iconColor: Colors.white,
          boxColor: AppTheme.amberIcon,
          pageBuilder: (BuildContext _) => const RoomMaintenancePage(),
        ),
    ];

    return Drawer(
      width: 268,
      backgroundColor: AppTheme.surfaceWhite,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.horizontal(right: Radius.circular(20)),
      ),
      child: SafeArea(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            // Top Brand Header
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 20, 20, 16),
              child: Column(
                children: [
                  Container(
                    width: 48,
                    height: 48,
                    decoration: BoxDecoration(
                      gradient: AppTheme.tealEmeraldGradient,
                      borderRadius: BorderRadius.circular(14),
                      boxShadow: const [AppTheme.tealGlowShadow],
                    ),
                    child: const Icon(
                      Icons.apartment_rounded,
                      color: Colors.white,
                      size: 26,
                    ),
                  ),
                  const SizedBox(height: 10),
                  const Text(
                    'CRC Smart Classroom',
                    style: TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.w700,
                      color: AppTheme.textPrimary,
                    ),
                  ),
                  const SizedBox(height: 2),
                  const Text(
                    'VNIT Nagpur',
                    style: TextStyle(
                      fontSize: 12,
                      color: AppTheme.textMuted,
                    ),
                  ),
                ],
              ),
            ),
            const Divider(height: 1),
            const SizedBox(height: 12),

            // Menu items
            Expanded(
              child: items.isEmpty
                  ? const Padding(
                      padding: EdgeInsets.all(20),
                      child: Text(
                        'No menu options available for your role.',
                        style: TextStyle(
                          color: AppTheme.textMuted,
                          fontSize: 13,
                        ),
                      ),
                    )
                  : ListView(
                      padding: const EdgeInsets.symmetric(horizontal: 12),
                      children: [
                        for (final item in items)
                          Container(
                            margin: const EdgeInsets.only(bottom: 10),
                            decoration: BoxDecoration(
                              color: AppTheme.surfaceWhite,
                              borderRadius: BorderRadius.circular(14),
                              border: Border.all(color: AppTheme.borderLight),
                              boxShadow: const [AppTheme.softCardShadow],
                            ),
                            child: ListTile(
                              contentPadding: const EdgeInsets.symmetric(
                                horizontal: 12,
                                vertical: 4,
                              ),
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(14),
                              ),
                              leading: Container(
                                width: 38,
                                height: 38,
                                decoration: BoxDecoration(
                                  color: item.boxColor,
                                  borderRadius: BorderRadius.circular(11),
                                ),
                                child: Icon(
                                  item.icon,
                                  color: item.iconColor,
                                  size: 20,
                                ),
                              ),
                              title: Text(
                                item.title,
                                style: const TextStyle(
                                  fontWeight: FontWeight.w600,
                                  fontSize: 14,
                                  color: AppTheme.textPrimary,
                                ),
                              ),
                              subtitle: Text(
                                item.subtitle,
                                style: const TextStyle(
                                  fontSize: 11,
                                  color: AppTheme.textMuted,
                                ),
                              ),
                              onTap: () {
                                Navigator.of(context).pop();
                                Navigator.push(
                                  context,
                                  MaterialPageRoute(
                                    builder: item.pageBuilder,
                                  ),
                                );
                              },
                            ),
                          ),
                      ],
                    ),
            ),

            // Bottom User Profile Card (Blue→Indigo gradient)
            Container(
              margin: const EdgeInsets.fromLTRB(12, 8, 12, 14),
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                gradient: AppTheme.blueIndigoGradient,
                borderRadius: BorderRadius.circular(16),
                boxShadow: const [AppTheme.blueGlowShadow],
              ),
              child: Row(
                children: [
                  CircleAvatar(
                    radius: 20,
                    backgroundColor: Colors.white,
                    child: Text(
                      initial,
                      style: const TextStyle(
                        color: AppTheme.blueIcon,
                        fontWeight: FontWeight.w700,
                        fontSize: 16,
                      ),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          session.displayName,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            color: Colors.white,
                            fontWeight: FontWeight.w700,
                            fontSize: 14,
                          ),
                        ),
                        Text(
                          session.roleLabel,
                          style: const TextStyle(
                            color: Colors.white70,
                            fontSize: 12,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
