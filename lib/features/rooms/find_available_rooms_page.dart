import 'package:flutter/material.dart';
import '../../core/powers.dart';
import '../../core/stub_feature_page.dart';

/// Option 2: Find Available Rooms (capacity, date, time -> shows free rooms).
class FindAvailableRoomsPage extends StatelessWidget {
  const FindAvailableRoomsPage({super.key});

  @override
  Widget build(BuildContext context) {
    return const StubFeaturePage(
      pageTitle: 'Find Available Rooms',
      powerName: AppPowers.findAvailableRooms,
      plannedSummary:
          'Will take capacity, date, and time and display all available rooms.',
    );
  }
}
