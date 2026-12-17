import 'package:flutter/material.dart';
import '../../core/powers.dart';
import '../../core/stub_feature_page.dart';

/// Option 4: Requests Status Page (for the requester to track & respond to offers).
class MyRequestsPage extends StatelessWidget {
  const MyRequestsPage({super.key});

  @override
  Widget build(BuildContext context) {
    return const StubFeaturePage(
      pageTitle: 'Requests Page (Requester)',
      powerName: AppPowers.myRequests,
      plannedSummary:
          'Will show your sent requests (PENDING / APPROVED / REJECTED / ALT_ROOM_OFFERED).',
    );
  }
}
