import 'package:flutter/material.dart';
import '../../core/powers.dart';
import '../../core/stub_feature_page.dart';

/// Option 6: Request Weekly Timetable (submit repeating weekly classes).
class RequestWeeklyTtPage extends StatelessWidget {
  const RequestWeeklyTtPage({super.key});

  @override
  Widget build(BuildContext context) {
    return const StubFeaturePage(
      pageTitle: 'Request Weekly Timetable',
      powerName: AppPowers.requestWeeklyTimetable,
      plannedSummary:
          'Will allow submitting repeating weekly timetable slots for a section.',
    );
  }
}
