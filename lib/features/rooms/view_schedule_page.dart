import 'package:flutter/material.dart';
import '../../core/powers.dart';
import '../../core/stub_feature_page.dart';

/// Option 1: View Schedule (date selector within current week; defaults to today).
class ViewSchedulePage extends StatelessWidget {
  const ViewSchedulePage({super.key});

  @override
  Widget build(BuildContext context) {
    return const StubFeaturePage(
      pageTitle: 'View Schedule',
      powerName: AppPowers.viewSchedule,
      plannedSummary:
          'Will show date picker for the current week (default today) and classes/room schedule.',
    );
  }
}
