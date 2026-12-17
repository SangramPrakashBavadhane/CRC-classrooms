import 'package:flutter/material.dart';
import '../../core/powers.dart';
import '../../core/stub_feature_page.dart';

/// Option 7: Request for Position (apply for CR or Professor role).
class RequestPositionPage extends StatelessWidget {
  const RequestPositionPage({super.key});

  @override
  Widget build(BuildContext context) {
    return const StubFeaturePage(
      pageTitle: 'Request for Position',
      powerName: AppPowers.requestForPosition,
      plannedSummary:
          'Will let users request CR (with section) or Professor position for Admin approval.',
    );
  }
}
