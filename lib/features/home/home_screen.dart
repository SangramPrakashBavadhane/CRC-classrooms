import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../core/powers.dart';
import '../../core/session_provider.dart';
import '../approvals/approvals_page.dart';
import '../my_classes/my_classes_page.dart';
import '../requests/my_requests_page.dart';
import '../requests/request_single_slot_page.dart';
import '../requests/request_weekly_tt_page.dart';
import '../rooms/find_available_rooms_page.dart';
import '../rooms/view_schedule_page.dart';
import 'sections/home_bottom_cta.dart';
import 'sections/home_center_banner.dart';
import 'sections/home_feature_list_section.dart';
import 'sections/home_header_section.dart';
import 'sections/home_top_bar.dart';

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

/// Home page: composes independent UI section widgets from `sections/`.
/// Feature visibility logic (`power_ids`) is completely unchanged.
class HomeScreen extends ConsumerWidget {
  final VoidCallback? onOpenMenu;
  final VoidCallback? onOpenProfileTab;

  const HomeScreen({
    super.key,
    this.onOpenMenu,
    this.onOpenProfileTab,
  });

  /// The 4 main options displayed inside the circular swipeable center banner.
  /// (`my_requests` is in the top bar icon; `request_single_slot` &
  /// `request_weekly_timetable` are in the bottom red buttons;
  /// `request_for_position`, `direct_allot`, `master_override`, and
  /// `room_maintenance` are in the left drawer.)
  static List<_FeatureOption> get _carouselFeatures => [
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
          title: 'My Classes',
          subtitle: 'View scheduled classes & cancel slots',
          icon: Icons.class_outlined,
          requiredAnyPowers: const [AppPowers.manageMyClasses],
          pageBuilder: (_) => const MyClassesPage(),
        ),
      ];

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final session = ref.watch(sessionProvider);
    final visibleOptions = _carouselFeatures
        .where((opt) => session.hasAnyPower(opt.requiredAnyPowers))
        .toList();

    final canRequestSingle = session.hasPower(AppPowers.requestSingleSlot);
    final canRequestTt = session.hasPower(AppPowers.requestWeeklyTimetable);
    final canViewRequests = session.hasPower(AppPowers.myRequests);

    final carouselItems = [
      for (final opt in visibleOptions)
        HomeFeatureItem(
          title: opt.title,
          subtitle: opt.subtitle,
          icon: opt.icon,
          onTap: () => Navigator.push(
            context,
            MaterialPageRoute(builder: opt.pageBuilder),
          ),
        ),
    ];

    return Container(
      color: const Color(0xFFF8FAFC),
      child: SafeArea(
        bottom: false,
        child: Column(
          children: [
            // 1. Floating top bar (Menu, My Requests, Profile)
            HomeTopBar(
              onMenuTap: () => onOpenMenu?.call(),
              onRequestsTap: canViewRequests
                  ? () => Navigator.push(
                        context,
                        MaterialPageRoute(
                          builder: (_) => const MyRequestsPage(),
                        ),
                      )
                  : null,
              onProfileTap: () => onOpenProfileTab?.call(),
            ),

            // 2. Centered header + circular swipeable rectangular box
            Expanded(
              child: ListView(
                padding: const EdgeInsets.only(bottom: 12),
                children: [
                  HomeHeaderSection(
                    displayName: session.displayName,
                    roleLabel: session.roleLabel,
                    sectionLabel: session.sectionLabel,
                  ),
                  const SizedBox(height: 12),
                  HomeCenterBanner(items: carouselItems),
                ],
              ),
            ),

            // 3. Bottom red pill buttons: "Single Slot" & "Book a TT"
            HomeBottomCta(
              onSingleSlotPressed: canRequestSingle
                  ? () => Navigator.push(
                        context,
                        MaterialPageRoute(
                          builder: (_) => const RequestSingleSlotPage(),
                        ),
                      )
                  : null,
              onBookTtPressed: canRequestTt
                  ? () => Navigator.push(
                        context,
                        MaterialPageRoute(
                          builder: (_) => const RequestWeeklyTtPage(),
                        ),
                      )
                  : null,
            ),
          ],
        ),
      ),
    );
  }
}
