import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../core/app_theme.dart';
import '../../core/powers.dart';
import '../../core/session_provider.dart';
import '../admin_tools/direct_allot_screen.dart';
import '../admin_tools/master_override_screen.dart';
import '../approvals/approvals_screen.dart';
import '../my_classes/my_classes_screen.dart';
import '../requests/book_timetable_screen.dart';
import '../rooms/find_room_screen.dart';
import '../rooms/today_schedule_screen.dart';

class _FeatureTileData {
  final String title;
  final String subtitle;
  final IconData icon;
  final Widget Function() builder;

  const _FeatureTileData({
    required this.title,
    required this.subtitle,
    required this.icon,
    required this.builder,
  });
}

/// Home tab: Welcome banner + grid of tiles rendered strictly from user powers.
class HomeScreen extends ConsumerWidget {
  const HomeScreen({super.key});

  List<_FeatureTileData> _tilesFor(SessionState session) {
    final tiles = <_FeatureTileData>[];

    if (session.hasPower(AppPowers.viewTodaySchedule)) {
      tiles.add(
        _FeatureTileData(
          title: "Today's Schedule",
          subtitle: 'Classes & 28-room grid',
          icon: Icons.grid_view_rounded,
          builder: () => const TodayScheduleScreen(),
        ),
      );
    }
    if (session.hasPower(AppPowers.findAvailableRoom)) {
      tiles.add(
        _FeatureTileData(
          title: 'Find a Room',
          subtitle: 'Search free slots',
          icon: Icons.search_rounded,
          builder: () => const FindRoomScreen(),
        ),
      );
    }
    if (session.hasPower(AppPowers.manageMyClasses)) {
      tiles.add(
        _FeatureTileData(
          title: 'My Classes',
          subtitle: 'ON/OFF & cancel range',
          icon: Icons.event_available_rounded,
          builder: () => const MyClassesScreen(),
        ),
      );
    }
    if (session.hasAnyPower([
      AppPowers.requestSingleSlot,
      AppPowers.requestWeeklyTimetable,
    ])) {
      tiles.add(
        _FeatureTileData(
          title: 'Book / Timetable',
          subtitle: session.hasPower(AppPowers.requestWeeklyTimetable)
              ? 'Single slot & weekly TT'
              : 'Request single slot',
          icon: Icons.edit_calendar_rounded,
          builder: () => const BookTimetableScreen(),
        ),
      );
    }
    if (session.hasPower(AppPowers.approveRequests)) {
      tiles.add(
        _FeatureTileData(
          title: 'Approvals',
          subtitle: 'Inbox & alternate rooms',
          icon: Icons.inbox_rounded,
          builder: () => const ApprovalsScreen(),
        ),
      );
    }
    if (session.hasPower(AppPowers.directAllot)) {
      tiles.add(
        _FeatureTileData(
          title: 'Direct Allotment',
          subtitle: 'Allot without request',
          icon: Icons.flash_on_rounded,
          builder: () => const DirectAllotScreen(),
        ),
      );
    }
    if (session.hasPower(AppPowers.masterOverride)) {
      tiles.add(
        _FeatureTileData(
          title: 'Master Override',
          subtitle: 'Exam block & notify',
          icon: Icons.gpp_maybe_rounded,
          builder: () => const MasterOverrideScreen(),
        ),
      );
    }

    return tiles;
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final session = ref.watch(sessionProvider);
    final tiles = _tilesFor(session);

    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        // Welcome banner
        Container(
          padding: const EdgeInsets.all(20),
          decoration: BoxDecoration(
            color: AppTheme.primaryNavy,
            borderRadius: BorderRadius.circular(14),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: const [
              Text(
                'Welcome to CRC',
                style: TextStyle(
                  color: Colors.white,
                  fontSize: 22,
                  fontWeight: FontWeight.bold,
                ),
              ),
              SizedBox(height: 6),
              Text(
                'Classroom Complex, VNIT Nagpur · 28 rooms (Floors 0–6)',
                style: TextStyle(color: Colors.white70, fontSize: 13),
              ),
            ],
          ),
        ),
        const SizedBox(height: 16),

        // Feature tiles grid (missing powers are never rendered)
        GridView.builder(
          shrinkWrap: true,
          physics: const NeverScrollableScrollPhysics(),
          itemCount: tiles.length,
          gridDelegate: const SliverGridDelegateWithMaxCrossAxisExtent(
            maxCrossAxisExtent: 210,
            mainAxisSpacing: 12,
            crossAxisSpacing: 12,
            childAspectRatio: 1.15,
          ),
          itemBuilder: (context, index) {
            final tile = tiles[index];
            return Card(
              clipBehavior: Clip.antiAlias,
              child: InkWell(
                onTap: () {
                  Navigator.push(
                    context,
                    MaterialPageRoute(builder: (_) => tile.builder()),
                  );
                },
                child: Padding(
                  padding: const EdgeInsets.all(14),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Icon(tile.icon, size: 30, color: AppTheme.primaryNavy),
                      const SizedBox(height: 10),
                      Text(
                        tile.title,
                        style: const TextStyle(
                          fontWeight: FontWeight.bold,
                          fontSize: 15,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        tile.subtitle,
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
