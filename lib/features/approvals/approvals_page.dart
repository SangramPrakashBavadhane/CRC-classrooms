import 'package:flutter/material.dart';
import '../../core/powers.dart';
import '../../core/stub_feature_page.dart';

/// Option 3: Approval Page (Admin reviews & approves/rejects/offers alt room).
class ApprovalsPage extends StatelessWidget {
  const ApprovalsPage({super.key});

  @override
  Widget build(BuildContext context) {
    return const StubFeaturePage(
      pageTitle: 'Approval Page',
      powerName: AppPowers.approvalPage,
      plannedSummary:
          'Will list pending single-slot and weekly timetable requests for approval.',
    );
  }
}
