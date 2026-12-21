import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../core/app_theme.dart';
import '../../core/powers.dart';
import '../../core/session_provider.dart';
import '../admin_tools/direct_allotment_page.dart';
import '../admin_tools/master_override_page.dart';
import '../admin_tools/room_maintenance_page.dart';
import '../approvals/approvals_page.dart';
import '../auth/request_position_page.dart';
import '../my_classes/my_classes_page.dart';
import '../requests/my_requests_page.dart';
import '../requests/request_single_slot_page.dart';
import '../requests/request_weekly_tt_page.dart';
import '../rooms/find_available_rooms_page.dart';
import '../rooms/view_schedule_page.dart';

class _FeatureOption {
  final String title;
  final String subtitle;
  final IconData icon;
  final List<String> requiredAnyPowers;
  final WidgetBuilder pageBuilder;

  const _FeatureOption({
    required this.title,
    required this.subtitle,
    required this.icon,
    required this.requiredAnyPowers,
    required this.pageBuilder,
  });
}

/// Home page: renders only tiles matching the logged-in user's `power_ids` from DB.
class HomeScreen extends ConsumerWidget {
  const HomeScreen({super.key});

  static List<_FeatureOption> get _features => [
    _FeatureOption(
      title: 'View Schedule',
      subtitle: 'Week schedule (defaults to today)',
      icon: Icons.calendar_today_rounded,
      requiredAnyPowers: const [AppPowers.viewSchedule],
      pageBuilder: (_) => const ViewSchedulePage(),
    ),
    _FeatureOption(
      title: 'Find Available Rooms',
      subtitle: 'Capacity, date & time filter',
      icon: Icons.meeting_room_outlined,
      requiredAnyPowers: const [AppPowers.findAvailableRooms],
      pageBuilder: (_) => const FindAvailableRoomsPage(),
    ),
    _FeatureOption(
      title: 'Approval Page',
      subtitle: 'Approve or reject requests',
      icon: Icons.fact_check_outlined,
      requiredAnyPowers: const [AppPowers.approvalPage],
      pageBuilder: (_) => const ApprovalsPage(),
    ),
    _FeatureOption(
      title: 'Requests Page',
      subtitle: 'Track sent requests & offers',
      icon: Icons.list_alt_rounded,
      requiredAnyPowers: const [AppPowers.myRequests],
      pageBuilder: (_) => const MyRequestsPage(),
    ),
    _FeatureOption(
      title: 'Request Single Slot',
      subtitle: 'Book a room for one date/time',
      icon: Icons.add_box_outlined,
      requiredAnyPowers: const [AppPowers.requestSingleSlot],
      pageBuilder: (_) => const RequestSingleSlotPage(),
    ),
    _FeatureOption(
      title: 'Request Weekly Timetable',
      subtitle: 'Submit repeating weekly classes',
      icon: Icons.date_range_rounded,
      requiredAnyPowers: const [AppPowers.requestWeeklyTimetable],
      pageBuilder: (_) => const RequestWeeklyTtPage(),
    ),
    _FeatureOption(
      title: 'Request for Position',
      subtitle: 'Apply for CR or Professor role',
      icon: Icons.badge_outlined,
      requiredAnyPowers: const [AppPowers.requestForPosition],
      pageBuilder: (_) => const RequestPositionPage(),
    ),
    _FeatureOption(
      title: 'My Classes',
      subtitle: 'View scheduled classes & cancel slots',
      icon: Icons.class_outlined,
      requiredAnyPowers: const [AppPowers.manageMyClasses],
      pageBuilder: (_) => const MyClassesPage(),
    ),
    _FeatureOption(
      title: 'Direct Allotment',
      subtitle: 'Allot single or weekly room immediately',
      icon: Icons.bolt_rounded,
      requiredAnyPowers: const [AppPowers.directAllot],
      pageBuilder: (_) => const DirectAllotmentPage(),
    ),
    _FeatureOption(
      title: 'Master Override',
      subtitle: 'Block rooms, cancel classes & notify',
      icon: Icons.block_rounded,
      requiredAnyPowers: const [AppPowers.masterOverride],
      pageBuilder: (_) => const MasterOverridePage(),
    ),
    _FeatureOption(
      title: 'Room Maintenance',
      subtitle: 'Toggle rooms active / under maintenance',
      icon: Icons.build_outlined,
      requiredAnyPowers: const [AppPowers.roomMaintenance],
      pageBuilder: (_) => const RoomMaintenancePage(),
    ),
  ];

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final session = ref.watch(sessionProvider);
    final visibleOptions = _features
        .where((opt) => session.hasAnyPower(opt.requiredAnyPowers))
        .toList();

    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        Container(
          padding: const EdgeInsets.all(20),
          decoration: BoxDecoration(
            color: AppTheme.primaryNavy,
            borderRadius: BorderRadius.circular(14),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'Welcome, ${session.displayName}',
                style: const TextStyle(
                  color: Colors.white,
                  fontSize: 22,
                  fontWeight: FontWeight.bold,
                ),
              ),
              const SizedBox(height: 6),
              Text(
                session.sectionLabel != null
                    ? '${session.roleLabel} · ${session.sectionLabel}'
                    : '${session.roleLabel} · Classroom Complex, VNIT Nagpur',
                style: const TextStyle(color: Colors.white70, fontSize: 13),
              ),
            ],
          ),
        ),
        const SizedBox(height: 16),
        GridView.builder(
          shrinkWrap: true,
          physics: const NeverScrollableScrollPhysics(),
          itemCount: visibleOptions.length,
          gridDelegate: const SliverGridDelegateWithMaxCrossAxisExtent(
            maxCrossAxisExtent: 220,
            mainAxisSpacing: 12,
            crossAxisSpacing: 12,
            childAspectRatio: 1.15,
          ),
          itemBuilder: (context, index) {
            final option = visibleOptions[index];
            return Card(
              clipBehavior: Clip.antiAlias,
              child: InkWell(
                onTap: () {
                  Navigator.push(
                    context,
                    MaterialPageRoute(builder: option.pageBuilder),
                  );
                },
                child: Padding(
                  padding: const EdgeInsets.all(14),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Icon(option.icon, size: 30, color: AppTheme.primaryNavy),
                      const SizedBox(height: 10),
                      Text(
                        option.title,
                        style: const TextStyle(
                          fontWeight: FontWeight.bold,
                          fontSize: 15,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        option.subtitle,
                        style: TextStyle(
                          fontSize: 12,
                          color: Colors.grey.shade700,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            );
          },
        ),
      ],
    );
  }
}
