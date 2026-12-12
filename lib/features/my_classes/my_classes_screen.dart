import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import '../../core/powers.dart';
import '../../core/session_provider.dart';

class _ControlledClass {
  final String id;
  final String inchargePersonId;
  final int dayOfWeek; // 1 = Mon .. 7 = Sun
  final String subject;
  final String timeRange;
  final String roomCode;
  final bool isWeekly;
  bool isOff;
  bool removalRequested;

  _ControlledClass({
    required this.id,
    required this.inchargePersonId,
    required this.dayOfWeek,
    required this.subject,
    required this.timeRange,
    required this.roomCode,
    required this.isWeekly,
    this.isOff = false,
    this.removalRequested = false,
  });
}

/// My Classes (everyone; empty state when user owns no classes):
/// - Day chips Mon..Sun
/// - ON/OFF switch for that date only (OFF -> room shows Free)
/// - "Cancel range" (from date to date, calls single-day cancel underneath)
/// - "Request removal" for weekly class (or "Delete directly" for Admin)
class MyClassesScreen extends ConsumerStatefulWidget {
  const MyClassesScreen({super.key});

  @override
  ConsumerState<MyClassesScreen> createState() => _MyClassesScreenState();
}

class _MyClassesScreenState extends ConsumerState<MyClassesScreen> {
  int _selectedDay = 1;

  static const List<String> _dayNames = [
    'Mon',
    'Tue',
    'Wed',
    'Thu',
    'Fri',
    'Sat',
    'Sun',
  ];

  // Sample weekly/single classes tied to preview person IDs
  final List<_ControlledClass> _items = [
    _ControlledClass(
      id: 'mc-1',
      inchargePersonId: 'preview-cr-1',
      dayOfWeek: 1,
      subject: 'Data Structures',
      timeRange: '10:00–11:00',
      roomCode: '2-1',
      isWeekly: true,
    ),
    _ControlledClass(
      id: 'mc-2',
      inchargePersonId: 'preview-cr-1',
      dayOfWeek: 5,
      subject: 'OS Extra Lab',
      timeRange: '11:00–12:00',
      roomCode: '3-2',
      isWeekly: false,
    ),
    _ControlledClass(
      id: 'mc-3',
      inchargePersonId: 'preview-prof-1',
      dayOfWeek: 1,
      subject: 'Compiler Design',
      timeRange: '11:00–12:00',
      roomCode: '2-2',
      isWeekly: true,
    ),
    _ControlledClass(
      id: 'mc-4',
      inchargePersonId: 'preview-prof-1',
      dayOfWeek: 3,
      subject: 'AI Seminar',
      timeRange: '15:00–16:00',
      roomCode: '4-1',
      isWeekly: false,
    ),
    _ControlledClass(
      id: 'mc-5',
      inchargePersonId: 'preview-admin-1',
      dayOfWeek: 2,
      subject: 'Institute Orientation',
      timeRange: '10:00–12:00',
      roomCode: '0-1',
      isWeekly: false,
    ),
  ];

  Future<void> _showCancelRangeDialog(_ControlledClass item) async {
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final range = await showDateRangePicker(
      context: context,
      firstDate: today,
      lastDate: today.add(const Duration(days: 6)),
      helpText: 'Cancel ${item.subject} over date range',
    );
    if (range == null || !mounted) return;

    final start = DateFormat('d MMM').format(range.start);
    final end = DateFormat('d MMM').format(range.end);
    setState(() => item.isOff = true);
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          'Cancelled ${item.subject} ($start → $end) via single-day API.',
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final session = ref.watch(sessionProvider);
    final isAdminDelete = session.hasPower(AppPowers.adminDeleteMaintenance);

    final myAll = _items
        .where((c) => c.inchargePersonId == session.personId)
        .toList();
    final dayFiltered =
        myAll.where((c) => c.dayOfWeek == _selectedDay).toList();

    return Scaffold(
      appBar: AppBar(title: const Text('My Classes')),
      body: myAll.isEmpty
          ? const Center(
              child: Padding(
                padding: EdgeInsets.all(24),
                child: Text(
                  'No classes are currently assigned with you as in-charge.',
                  textAlign: TextAlign.center,
                ),
              ),
            )
          : ListView(
              padding: const EdgeInsets.all(16),
              children: [
                SingleChildScrollView(
                  scrollDirection: Axis.horizontal,
                  child: Row(
                    children: [
                      for (int d = 1; d <= 7; d++)
                        Padding(
                          padding: const EdgeInsets.only(right: 6),
                          child: ChoiceChip(
                            label: Text(_dayNames[d - 1]),
                            selected: _selectedDay == d,
                            onSelected: (_) => setState(() => _selectedDay = d),
                          ),
                        ),
                    ],
                  ),
                ),
                const SizedBox(height: 12),
                if (dayFiltered.isEmpty)
                  Card(
                    child: Padding(
                      padding: const EdgeInsets.all(16),
                      child: Text(
                        'No classes assigned to you on ${_dayNames[_selectedDay - 1]}.',
                      ),
                    ),
                  ),
                for (final item in dayFiltered)
                  Card(
                    child: Padding(
                      padding: const EdgeInsets.all(12),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      '${item.subject} · Room ${item.roomCode}',
                                      style: Theme.of(context)
                                          .textTheme
                                          .titleMedium,
                                    ),
                                    const SizedBox(height: 4),
                                    Wrap(
                                      spacing: 8,
                                      children: [
                                        Text(item.timeRange),
                                        Chip(
                                          label: Text(
                                            item.isWeekly ? 'Weekly' : 'Single',
                                          ),
                                          visualDensity: VisualDensity.compact,
                                        ),
                                      ],
                                    ),
                                  ],
                                ),
                              ),
                              Switch(
                                value: !item.isOff,
                                onChanged: (isOn) {
                                  setState(() => item.isOff = !isOn);
                                },
                              ),
                            ],
                          ),
                          if (item.isOff)
                            Padding(
                              padding: const EdgeInsets.only(top: 4),
                              child: Text(
                                'OFF for this day — room shows Free',
                                style: TextStyle(
                                  color: Colors.green.shade800,
                                  fontWeight: FontWeight.w600,
                                  fontSize: 12,
                                ),
                              ),
                            ),
                          const Divider(height: 18),
                          Wrap(
                            spacing: 8,
                            children: [
                              OutlinedButton.icon(
                                onPressed: () => _showCancelRangeDialog(item),
                                icon: const Icon(Icons.date_range, size: 16),
                                label: const Text('Cancel range'),
                              ),
                              if (item.isWeekly)
                                TextButton(
                                  onPressed: item.removalRequested
                                      ? null
                                      : () {
                                          setState(
                                            () => item.removalRequested = true,
                                          );
                                          ScaffoldMessenger.of(context)
                                              .showSnackBar(
                                            const SnackBar(
                                              content: Text(
                                                'Removal request sent to Admin.',
                                              ),
                                            ),
                                          );
                                        },
                                  child: Text(
                                    item.removalRequested
                                        ? 'Removal Pending'
                                        : 'Request removal',
                                  ),
                                ),
                              if (isAdminDelete)
                                TextButton.icon(
                                  style: TextButton.styleFrom(
                                    foregroundColor: Colors.red,
                                  ),
                                  onPressed: () {
                                    setState(() => _items.remove(item));
                                  },
                                  icon: const Icon(Icons.delete_outline, size: 16),
                                  label: const Text('Delete directly'),
                                ),
                            ],
                          ),
                        ],
                      ),
                    ),
                  ),
              ],
            ),
    );
  }
}
