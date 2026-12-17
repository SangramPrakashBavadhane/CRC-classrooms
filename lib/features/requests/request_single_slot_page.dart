import 'package:flutter/material.dart';
import '../../core/powers.dart';
import '../../core/stub_feature_page.dart';

/// Option 5: Request Single Slot (book one specific date & time).
class RequestSingleSlotPage extends StatelessWidget {
  const RequestSingleSlotPage({super.key});

  @override
  Widget build(BuildContext context) {
    return const StubFeaturePage(
      pageTitle: 'Request Single Slot',
      powerName: AppPowers.requestSingleSlot,
      plannedSummary:
          'Will provide the single-slot booking form (date, time, room, purpose, in-charge).',
    );
  }
}
