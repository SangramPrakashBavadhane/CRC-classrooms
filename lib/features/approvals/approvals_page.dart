import 'package:flutter/material.dart';
import 'tabs/position_approvals_tab.dart';
import 'tabs/single_slot_approvals_tab.dart';
import 'tabs/weekly_tt_approvals_tab.dart';

/// Option 3: Approval Page (keeps top bar fixed, swaps the body across 3 separate files).
class ApprovalsPage extends StatefulWidget {
  const ApprovalsPage({super.key});

  @override
  State<ApprovalsPage> createState() => _ApprovalsPageState();
}

class _ApprovalsPageState extends State<ApprovalsPage> {
  int _selectedTab = 0;

  static const List<Widget> _tabBodies = [
    SingleSlotApprovalsTab(),
    WeeklyTtApprovalsTab(),
    PositionApprovalsTab(),
  ];

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Approval Page')),
      body: Column(
        children: [
          Container(
            color: Colors.white,
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
            child: SegmentedButton<int>(
              showSelectedIcon: false,
              segments: const [
                ButtonSegment(value: 0, label: Text('Single Slots')),
                ButtonSegment(value: 1, label: Text('Weekly TT')),
                ButtonSegment(value: 2, label: Text('Positions')),
              ],
              selected: {_selectedTab},
              onSelectionChanged: (v) => setState(() => _selectedTab = v.first),
            ),
          ),
          const Divider(height: 1),
          Expanded(child: _tabBodies[_selectedTab]),
        ],
      ),
    );
  }
}
